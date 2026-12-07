
{ ============================================================================
  AsWish.Services.Render

  HTML rendering service. Generates static HTML from .AsWish data
  for human review in WebView2 (P2) or external browser (P1).
  ============================================================================ }

unit AsWish.Services.Render;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  AsWish.Services.Scan,
  AsWish.Models,
  AsWish.Services.SpecStore;

type
  /// <summary>Health metrics for the index dashboard (BUG-9 §2.2).
  /// Pure computation over node lists (+ optional issues).</summary>
  THealthMetrics = record
    TotalNodes: Integer;
    ConfirmedNodes: Integer;   // GenStatus = gsConfirmed
    CoveragePct: Double;       // ConfirmedNodes / TotalNodes * 100 (0 if none)
    AvgConfidence: Double;     // low=0.3 / medium=0.7 / high=1.0, mean
    DecisionBacklog: Integer;  // issues with Status = issOpen
    FogCount: Integer;         // nodes with HasFogState and FogState <> fsClear
    HighRiskOpen: Integer;     // issues Status=issOpen and Severity in (isCritical,isHigh)
  end;

  TAsWishRenderService = class(TInterfacedObject)
  private
    FBasePath: string;
    FLocale: string;
    function HtmlEscape(const S: string): string;
    function PageHeader(const ATitle: string): string;
    function PageFooter: string;
    function StatusBadge(const AStatus: string): string;
    function ConfidenceBadge(const AConf: string): string;
    function SourceLayerBadge(const ALayer: string): string;
    // CSS slug for a fog state: underscores -> hyphens (bugfix.md BUG-12),
    // so badge-fog-unknown-unknowns matches the hyphen style of badge-fog-misty.
    function FogStateCssClass(AFog: AsWish.Models.TFogState): string;
    /// <summary>Locale-aware UI text: returns AZh when the review pages are
    ///  rendered for a Chinese Windows locale, else AEn. Only used for
    ///  human-visible chrome (titles/buttons/hints), never for YAML keys.</summary>
    function T(const AEn, AZh: string): string;
    function YamlEscape(const S: string): string;
    /// <summary>Evidence id rendered as a link into evidence.html when that
    ///  page has been written, otherwise the bare code. Tree pages are also
    ///  rendered standalone (and in isolation), so a link must never point at
    ///  a page that was not generated in the same run.</summary>
    function EvidenceRefHtml(const ARefId, ARelevance: string): string;
  public
    procedure Initialize(const AAsWishPath: string);
    procedure RenderScanReport(AScan: TAsWishScanService;
      const AProjectName, AProjectType: string);
    procedure RenderIndex(const AProjectName: string; ATotalFiles: Integer;
      AFunc, AModule, AView, AData: TList<TSpecNode>;
      AIssues: TList<TSpecIssue>; AHasDataTree: Boolean = True);
    procedure RenderTree(const ATreeName, ATreeTitle: string;
      ANodes: System.Generics.Collections.TList<AsWish.Models.TSpecNode>);
    /// <summary>Render the evidence catalog (source-evidence.yaml) as
    ///  evidence.html, one anchored entry per row, so the evidence ids
    ///  printed in tree pages resolve to a real path / lines / excerpt
    ///  instead of being an opaque code. nil or an empty list renders the
    ///  "no evidence" state rather than failing.</summary>
    procedure RenderEvidencePage(
      AEvidence: System.Generics.Collections.TList<TSpecEvidence>;
      const AProjectName: string = '');
    /// <summary>The one canonical page sequence: dashboard, then the four
    ///  trees in a fixed order, then the problem list, then the bundles page
    ///  when the project has one. Every entry point (desktop scan, desktop
    ///  reload, CLI scan) calls this instead of listing the RenderXxx calls
    ///  itself -- the sequences had drifted apart, and a page added to one
    ///  entry point stayed missing from the others with nothing to catch it.
    ///  Pages that only some entry points produce (scan report, evidence
    ///  catalog, decisions, difference) stay explicit call sites before or
    ///  after this one.</summary>
    procedure RenderStandardPages(const AProjectName: string;
      ATotalFiles: Integer; AFunc, AModule, AView, AData: TList<TSpecNode>;
      AIssues: TList<TSpecIssue>; AStore: TAsWishStoreService = nil);
    procedure RenderProblemsPage(
      AFuncNodes, AModuleNodes, AViewNodes, ADataNodes: TList<TSpecNode>;
      AIssues: TList<TSpecIssue>);
    procedure RenderBundlesPage(
      ABundles: TList<TSemanticBundle>;
      AFuncNodes, AModuleNodes, AViewNodes, ADataNodes: TList<TSpecNode>);
    /// <summary>Render a single-node detail page (node-detail.html) shown
    ///  in the main view when the user clicks a tree node.</summary>
    procedure RenderNodeDetail(const ANode: TSpecNode);
    /// <summary>Render the 4-layer ChangeSet review surface (changeset-review.html)
    ///  implementing 0-9 universal choice protocol and decision actions.</summary>
    procedure RenderChangeSetReviewPage(const AChangeSet: TChangeSet;
      ANodes: TList<TSpecNode>; const AProjectName: string = '';
      const ACommonsWarning: string = '');
    /// <summary>Render deterministic View Spec Visual Preview (visual-preview.html)
    ///  representing structural wireframes (Page -> Section -> Component -> Hierarchy, WO-20260830-0028).</summary>
    procedure RenderVisualPreview(AViewNodes: TList<TSpecNode>;
      const AProjectName: string; const ARendererVersion: string = 'wireframe-v1.0');
    procedure RenderDifferencePage(const AReport: TSpecDifferenceReport;
      const AProjectName: string = '');
    procedure RenderDecisionsPage(const ADecisions: TArray<TSpecDecision>;
      const AProjectName: string = '');
    /// <summary>Compute health metrics over 4 trees (+ optional issues).
    /// nil lists are treated as empty. Pure — no IO.</summary>
    class function ComputeHealthMetrics(AFunc, AModule, AView, AData: TList<TSpecNode>;
      AIssues: TList<TSpecIssue> = nil): THealthMetrics; static;
    /// <summary>Count broken cross-tree references (orphan refs).
    /// Shared by RenderIndex summary and RenderProblemsPage detail.</summary>
    class function CountCrossTreeConflicts(AFunc, AModule, AView, AData: TList<TSpecNode>): Integer; static;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  System.StrUtils,
  System.Generics.Defaults,
  Winapi.Windows,
  AsWish.Services.RenderDiff,
  AsWish.Services.Render.Trees,
  AsWish.Services.Render.Evidence,
  AsWish.Services.Render.Pages;

procedure TAsWishRenderService.Initialize(const AAsWishPath: string);
begin
  FBasePath := TPath.Combine(AAsWishPath, 'html');
  if not TDirectory.Exists(FBasePath) then
    TDirectory.CreateDirectory(FBasePath);

  // Detect the Windows UI language once so review pages render localized
  // chrome (titles/buttons/hints). Same normalization as the desktop shell.
  FLocale := 'en-US';
  var LLocale: array[0..84] of WideChar;
  if GetUserDefaultLocaleName(LLocale, Length(LLocale)) > 1 then
  begin
    var LL := string(PWideChar(@LLocale[0])).ToLower;
    if LL.StartsWith('zh-hans') or LL.StartsWith('zh-cn')
       or LL.StartsWith('zh-sg') or (LL = 'zh') then
      FLocale := 'zh-CN'
    else if LL.StartsWith('zh-hant') or LL.StartsWith('zh-tw')
            or LL.StartsWith('zh-hk') or LL.StartsWith('zh-mo') then
      FLocale := 'zh-TW';
  end;
end;

function TAsWishRenderService.T(const AEn, AZh: string): string;
begin
  if FLocale = 'zh-CN' then
    Result := AZh
  else
    Result := AEn;
end;

function TAsWishRenderService.HtmlEscape(const S: string): string;
begin
  Result := S
    .Replace('&', '&amp;')
    .Replace('<', '&lt;')
    .Replace('>', '&gt;')
    .Replace('"', '&quot;');
end;

function TAsWishRenderService.YamlEscape(const S: string): string;
begin
  Result := '"' + S.Replace('\', '\\').Replace('"', '\"').Replace(#13, ' ').Replace(#10, ' ') + '"';
end;

function TAsWishRenderService.PageHeader(const ATitle: string): string;
begin
  Result :=
    '<!DOCTYPE html>' + sLineBreak +
    '<html lang="en">' + sLineBreak +
    '<head>' + sLineBreak +
    '  <meta charset="UTF-8">' + sLineBreak +
    '  <title>' + HtmlEscape(ATitle) + ' - AsWish</title>' + sLineBreak +
    '  <style>' + sLineBreak +
    '    :root {' + sLineBreak +
    '      --bg-color: #ffffff; --text-color: #1e293b; --card-bg: #f8fafc; --card-border: #e2e8f0;' + sLineBreak +
    '      --choice-opt-bg: #eff6ff; --choice-opt-text: #1e40af; --choice-opt-border: #bfdbfe;' + sLineBreak +
    '      --choice-rec-border: #2563eb; --choice-regen-bg: #f5f3ff; --choice-regen-text: #6b21a8;' + sLineBreak +
    '      --choice-regen-border: #ddd6fe; --choice-input-bg: #ecfdf5; --choice-input-text: #065f46;' + sLineBreak +
    '      --choice-input-border: #a7f3d0; --choice-back-bg: #f8fafc; --choice-back-text: #475569;' + sLineBreak +
    '      --choice-back-border: #cbd5e1; --badge-explicit-bg: #dbeafe; --badge-explicit-text: #1e40af;' + sLineBreak +
    '      --badge-inferred-bg: #fef3c7; --badge-inferred-text: #92400e; --badge-unknown-bg: #f3f4f6;' + sLineBreak +
    '      --badge-unknown-text: #4b5563;' + sLineBreak +
    '    }' + sLineBreak +
    '    @media (prefers-color-scheme: dark) {' + sLineBreak +
    '      :root {' + sLineBreak +
    '        --bg-color: #0f172a; --text-color: #f1f5f9; --card-bg: #1e293b; --card-border: #334155;' + sLineBreak +
    '        --choice-opt-bg: #1e293b; --choice-opt-text: #93c5fd; --choice-opt-border: #3b82f6;' + sLineBreak +
    '        --choice-rec-border: #60a5fa; --choice-regen-bg: #2e1065; --choice-regen-text: #c084fc;' + sLineBreak +
    '        --choice-regen-border: #7c3aed; --choice-input-bg: #064e3b; --choice-input-text: #34d399;' + sLineBreak +
    '        --choice-input-border: #059669; --choice-back-bg: #1e293b; --choice-back-text: #94a3b8;' + sLineBreak +
    '        --choice-back-border: #475569; --badge-explicit-bg: #1e3a8a; --badge-explicit-text: #bfdbfe;' + sLineBreak +
    '        --badge-inferred-bg: #78350f; --badge-inferred-text: #fde68a; --badge-unknown-bg: #374151;' + sLineBreak +
    '        --badge-unknown-text: #d1d5db;' + sLineBreak +
    '      }' + sLineBreak +
    '    }' + sLineBreak +
    '    body { font-family: -apple-system, "Segoe UI", sans-serif; margin: 2em; color: var(--text-color); background: var(--bg-color); }' + sLineBreak +
    '    h1 { border-bottom: 2px solid #4a90e2; padding-bottom: 0.5em; }' + sLineBreak +
    '    h2 { color: #4a90e2; margin-top: 1.5em; }' + sLineBreak +
    '    .stat { display: inline-block; margin: 0.5em 1em 0.5em 0; padding: 0.5em 1em;' + sLineBreak +
    '            background: var(--card-bg); border-left: 3px solid #4a90e2; border-radius: 4px; }' + sLineBreak +
    '    .stat strong { display: block; font-size: 1.5em; color: #4a90e2; }' + sLineBreak +
    '    .file-list { background: var(--card-bg); padding: 1em; border-radius: 4px; max-height: 400px; overflow-y: auto; }' + sLineBreak +
    '    .file-list code { display: block; padding: 0.2em 0; font-size: 0.9em; }' + sLineBreak +
    '    .badge { display: inline-block; padding: 0.2em 0.6em; border-radius: 3px;' + sLineBreak +
    '             font-size: 0.85em; margin-right: 0.5em; }' + sLineBreak +
    '    .badge-doc { background: #e3f2fd; color: #1976d2; }' + sLineBreak +
    '    .badge-code { background: #f3e5f5; color: #7b1fa2; }' + sLineBreak +
    '    .badge-ui { background: #fff3e0; color: #f57c00; }' + sLineBreak +
    '    .badge-config { background: #e8f5e9; color: #388e3c; }' + sLineBreak +
    '    .badge-ai { background: #fce4ec; color: #c2185b; }' + sLineBreak +
    '    .badge-source-explicit { background: var(--badge-explicit-bg); color: var(--badge-explicit-text); font-weight: bold; }' + sLineBreak +
    '    .badge-source-inferred { background: var(--badge-inferred-bg); color: var(--badge-inferred-text); font-weight: bold; }' + sLineBreak +
    '    .badge-source-unknown  { background: var(--badge-unknown-bg); color: var(--badge-unknown-text); font-weight: bold; }' + sLineBreak +
    '    .card { background: var(--card-bg); border: 1px solid var(--card-border); border-radius: 8px; padding: 1.2em; margin-bottom: 1.2em; }' + sLineBreak +
    '    .card-i-said { border-left: 4px solid #3b82f6; }' + sLineBreak +
    '    .card-ai-understood { border-left: 4px solid #8b5cf6; }' + sLineBreak +
    '    .card-changes { border-left: 4px solid #10b981; }' + sLineBreak +
    '    .card-decision { border-left: 4px solid #f59e0b; }' + sLineBreak +
    '    .intent-box { background: rgba(59, 130, 246, 0.08); padding: 1em; border-radius: 6px; }' + sLineBreak +
    '    .intent-text { font-size: 1.15em; font-style: italic; margin: 0 0 0.5em 0; }' + sLineBreak +
    '    .intent-meta { font-size: 0.85em; color: #64748b; display: flex; gap: 1.5em; }' + sLineBreak +
    '    .changes-table { width: 100%; border-collapse: collapse; margin-top: 0.8em; }' + sLineBreak +
    '    .changes-table th, .changes-table td { border: 1px solid var(--card-border); padding: 0.6em 0.8em; text-align: left; }' + sLineBreak +
    '    .changes-table th { background: rgba(0,0,0,0.03); }' + sLineBreak +
    '    .diff-before { background: #fee2e2; color: #991b1b; padding: 0.2em 0.4em; border-radius: 3px; text-decoration: line-through; }' + sLineBreak +
    '    .diff-after  { background: #dcfce7; color: #166534; padding: 0.2em 0.4em; border-radius: 3px; font-weight: 600; }' + sLineBreak +
    '    .choice-container { display: flex; flex-direction: column; gap: 0.5em; margin-top: 0.8em; }' + sLineBreak +
    '    .btn-choice { display: flex; align-items: center; width: 100%; text-align: left; padding: 0.8em 1em; border-radius: 6px; font-size: 0.95em; cursor: pointer; transition: all 0.15s ease; border: 1px solid transparent; }' + sLineBreak +
    '    .btn-choice-opt { background: var(--choice-opt-bg); color: var(--choice-opt-text); border-color: var(--choice-opt-border); }' + sLineBreak +
    '    .btn-choice-rec { border: 2px solid var(--choice-rec-border); font-weight: bold; }' + sLineBreak +
    '    .btn-choice-danger { background: #fef2f2; color: #991b1b; border-color: #fecaca; }' + sLineBreak +
    '    .btn-choice-regen { background: var(--choice-regen-bg); color: var(--choice-regen-text); border-color: var(--choice-regen-border); }' + sLineBreak +
    '    .btn-choice-input { background: var(--choice-input-bg); color: var(--choice-input-text); border-color: var(--choice-input-border); }' + sLineBreak +
    '    .btn-choice-back { background: var(--choice-back-bg); color: var(--choice-back-text); border-color: var(--choice-back-border); }' + sLineBreak +
    '    .choice-key { font-family: monospace; font-weight: bold; margin-right: 0.8em; font-size: 1.1em; }' + sLineBreak +
    '    .choice-divider { height: 1px; background: var(--card-border); margin: 0.5em 0; }' + sLineBreak +
    '    .rec-badge { margin-left: auto; background: #2563eb; color: #fff; font-size: 0.75em; padding: 0.2em 0.5em; border-radius: 4px; }' + sLineBreak +
    '    .form-panel { background: var(--card-bg); border: 1px solid var(--card-border); border-radius: 6px; padding: 1em; margin-top: 1em; }' + sLineBreak +
    '    .form-textarea { width: 100%; min-height: 80px; padding: 0.6em; border-radius: 4px; border: 1px solid var(--card-border); font-family: inherit; font-size: 0.95em; box-sizing: border-box; }' + sLineBreak +
    '    .form-actions { margin-top: 0.6em; display: flex; gap: 0.6em; }' + sLineBreak +
    '    .btn-primary { background: #2563eb; color: #fff; border: none; padding: 0.5em 1em; border-radius: 4px; cursor: pointer; font-weight: 500; }' + sLineBreak +
    '    .btn-secondary { background: #64748b; color: #fff; border: none; padding: 0.5em 1em; border-radius: 4px; cursor: pointer; }' + sLineBreak +
    '    .status-banner { margin-top: 1em; padding: 0.8em 1.2em; border-radius: 6px; font-weight: 500; }' + sLineBreak +
    '    .status-success { background: #dcfce7; color: #166534; border: 1px solid #86efac; }' + sLineBreak +
    '    .status-danger { background: #fee2e2; color: #991b1b; border: 1px solid #fca5a5; }' + sLineBreak +
    '    .status-info { background: #e0f2fe; color: #075985; border: 1px solid #7dd3fc; }' + sLineBreak +
    '    .wireframe-canvas { display: flex; flex-direction: column; gap: 1.5em; }' + sLineBreak +
    '    .wf-box { background: var(--bg-color); transition: all 0.2s ease; }' + sLineBreak +
    '    .wf-page { border: 2px solid #334155; border-radius: 8px; padding: 1.2em; box-shadow: 0 4px 6px -1px rgba(0, 0, 0, 0.1); }' + sLineBreak +
    '    .wf-section { border: 2px dashed #64748b; border-radius: 6px; padding: 1em; margin: 0.8em 0; background: var(--card-bg); }' + sLineBreak +
    '    .wf-component { border: 1.5px solid #94a3b8; border-radius: 4px; padding: 0.6em 0.8em; margin: 0.5em 0; }' + sLineBreak +
    '    .wf-header { display: flex; align-items: center; gap: 0.6em; margin-bottom: 0.4em; }' + sLineBreak +
    '    .wf-kind-badge { font-size: 0.75em; text-transform: uppercase; font-weight: bold; background: #e2e8f0; color: #334155; padding: 0.15em 0.4em; border-radius: 3px; }' + sLineBreak +
    '    .wf-title { font-size: 1.05em; color: var(--text-color); }' + sLineBreak +
    '    .wf-id { font-size: 0.85em; color: #64748b; font-family: monospace; }' + sLineBreak +
    '    .wf-summary { font-size: 0.9em; color: #475569; margin: 0.3em 0; }' + sLineBreak +
    '    .wf-children { margin-top: 0.8em; padding-left: 1.2em; border-left: 2px solid #cbd5e1; display: flex; flex-direction: column; gap: 0.6em; }' + sLineBreak +
    '    footer { margin-top: 3em; padding-top: 1em; border-top: 1px solid var(--card-border);' + sLineBreak +
    '             color: #999; font-size: 0.85em; }' + sLineBreak +
    '  </style>' + sLineBreak +
    '</head>' + sLineBreak +
    '<body>' + sLineBreak;
end;

function TAsWishRenderService.PageFooter: string;
begin
  Result :=
    '<footer>' + sLineBreak +
    '  Generated by AsWish at ' +
    HtmlEscape(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + sLineBreak +
    '</footer>' + sLineBreak +
    '</body>' + sLineBreak +
    '</html>' + sLineBreak;
end;

procedure TAsWishRenderService.RenderScanReport(AScan: TAsWishScanService;
  const AProjectName, AProjectType: string);
begin
  TAsWishRenderPages.RenderScanReport(FBasePath, FLocale, AScan, AProjectName, AProjectType);
end;

procedure TAsWishRenderService.RenderIndex(const AProjectName: string;
  ATotalFiles: Integer; AFunc, AModule, AView, AData: TList<TSpecNode>;
  AIssues: TList<TSpecIssue>; AHasDataTree: Boolean);
begin
  TAsWishRenderPages.RenderIndex(FBasePath, FLocale, AProjectName, ATotalFiles, AFunc, AModule, AView, AData, AIssues, AHasDataTree);
end;

function TAsWishRenderService.EvidenceRefHtml(const ARefId, ARelevance: string): string;
var
  LTarget: string;
begin
  if TFile.Exists(TPath.Combine(FBasePath, 'evidence.html')) then
    LTarget := 'evidence.html#' + ARefId
  else
    LTarget := '';

  if LTarget = '' then
  begin
    Result := '<span class="trust-item trust-ref">';
    Result := Result + HtmlEscape(ARefId);
  end
  else
  begin
    Result := '<a class="trust-item trust-ref" href="' + HtmlEscape(LTarget) + '">';
    Result := Result + HtmlEscape(ARefId);
  end;
  if ARelevance <> '' then
    Result := Result + ' <span class="trust-relevance">' +
      HtmlEscape(ARelevance) + '</span>';
  if LTarget = '' then
    Result := Result + '</span>'
  else
    Result := Result + '</a>';
end;

function TAsWishRenderService.StatusBadge(const AStatus: string): string;
begin
  Result := '<span class="badge badge-' + AStatus + '">' +
    HtmlEscape(AStatus) + '</span>';
end;

function TAsWishRenderService.ConfidenceBadge(const AConf: string): string;
begin
  Result := '<span class="badge badge-conf-' + AConf + '">' +
    HtmlEscape(AConf) + '</span>';
end;

function TAsWishRenderService.SourceLayerBadge(const ALayer: string): string;
begin
  Result := '<span class="badge badge-source">' + HtmlEscape(ALayer) + '</span>';
end;

function TAsWishRenderService.FogStateCssClass(
  AFog: AsWish.Models.TFogState): string;
begin
  // FogStateToStr returns YAML-style 'unknown_unknowns'; CSS class slugs use
  // hyphens to match badge-fog-misty / badge-fog-foggy.
  Result := AsWish.Models.TSpecEnums.FogStateToStr(AFog).Replace('_', '-');
end;

procedure TAsWishRenderService.RenderTree(const ATreeName, ATreeTitle: string;
  ANodes: System.Generics.Collections.TList<AsWish.Models.TSpecNode>);
begin
  TAsWishRenderTrees.RenderTree(FBasePath, FLocale, ATreeName, ATreeTitle, ANodes);
end;

procedure TAsWishRenderService.RenderEvidencePage(
  AEvidence: System.Generics.Collections.TList<TSpecEvidence>;
  const AProjectName: string);
begin
  TAsWishRenderEvidence.RenderEvidencePage(FBasePath, FLocale, AEvidence, AProjectName);
end;

procedure TAsWishRenderService.RenderStandardPages(const AProjectName: string;
  ATotalFiles: Integer; AFunc, AModule, AView, AData: TList<TSpecNode>;
  AIssues: TList<TSpecIssue>; AStore: TAsWishStoreService);
var
  LHasData: Boolean;
begin
  LHasData := (AData <> nil) and (AData.Count > 0);

  RenderIndex(AProjectName, ATotalFiles, AFunc, AModule, AView, AData,
    AIssues, LHasData);

  RenderTree('function-tree', 'Function Tree', AFunc);
  RenderTree('module-tree', 'Module Tree', AModule);
  RenderTree('view-tree', 'View Tree', AView);
  if LHasData then
    RenderTree('data-tree', 'Data Tree', AData);

  RenderProblemsPage(AFunc, AModule, AView, AData, AIssues);

  // The bundles page is the one part of the sequence that depends on a file
  // the scan did not necessarily produce, so the store is optional: without
  // it the caller is rendering a page set that has no bundles.
  if AStore <> nil then
  begin
    var LBundlePath := TPath.Combine(TPath.GetDirectoryName(FBasePath),
      'bundles.yaml');
    if TFile.Exists(LBundlePath) then
    begin
      var LBundles := AStore.ReadBundlesFile(LBundlePath);
      try
        RenderBundlesPage(LBundles, AFunc, AModule, AView, AData);
      finally
        LBundles.Free;
      end;
    end;
  end;
end;

procedure TAsWishRenderService.RenderProblemsPage(
  AFuncNodes, AModuleNodes, AViewNodes, ADataNodes: TList<TSpecNode>;
  AIssues: TList<TSpecIssue>);
begin
  TAsWishRenderEvidence.RenderProblemsPage(FBasePath, FLocale, AFuncNodes, AModuleNodes, AViewNodes, ADataNodes, AIssues);
end;

procedure TAsWishRenderService.RenderBundlesPage(
  ABundles: TList<TSemanticBundle>;
  AFuncNodes, AModuleNodes, AViewNodes, ADataNodes: TList<TSpecNode>);
begin
  TAsWishRenderEvidence.RenderBundlesPage(FBasePath, FLocale, ABundles, AFuncNodes, AModuleNodes, AViewNodes, ADataNodes);
end;

procedure TAsWishRenderService.RenderNodeDetail(const ANode: TSpecNode);
begin
  TAsWishRenderEvidence.RenderNodeDetail(FBasePath, FLocale, ANode);
end;

procedure TAsWishRenderService.RenderChangeSetReviewPage(
  const AChangeSet: TChangeSet; ANodes: TList<TSpecNode>;
  const AProjectName: string; const ACommonsWarning: string);
begin
  TAsWishRenderPages.RenderChangeSetReviewPage(FBasePath, FLocale, AChangeSet, ANodes, AProjectName, ACommonsWarning);
end;

class function TAsWishRenderService.ComputeHealthMetrics(AFunc, AModule, AView,
  AData: TList<TSpecNode>; AIssues: TList<TSpecIssue>): THealthMetrics;
var
  LConfSum: Double;
  LCount: Integer;
  LI: TSpecIssue;

  procedure Scan(ANodes: TList<TSpecNode>);
  var
    LN2: TSpecNode;
    LCV: Double;
  begin
    if ANodes = nil then Exit;
    for LN2 in ANodes do
    begin
      Inc(Result.TotalNodes);
      case LN2.Confidence of
        clLow:    LCV := 0.3;
        clMedium: LCV := 0.7;
        clHigh:   LCV := 1.0;
      else
        LCV := 0.7;
      end;
      LConfSum := LConfSum + LCV;
      Inc(LCount);
      if LN2.GenStatus = gsConfirmed then
        Inc(Result.ConfirmedNodes);
      if LN2.HasFogState and (LN2.FogState <> fsClear) then
        Inc(Result.FogCount);
    end;
  end;

begin
  Result := Default(THealthMetrics);
  LConfSum := 0; LCount := 0;
  Scan(AFunc);
  Scan(AModule);
  Scan(AView);
  Scan(AData);
  if LCount > 0 then
    Result.AvgConfidence := LConfSum / LCount;
  if Result.TotalNodes > 0 then
    Result.CoveragePct := (Result.ConfirmedNodes / Result.TotalNodes) * 100.0;
  if AIssues <> nil then
    for LI in AIssues do
    begin
      if LI.Status = issOpen then
      begin
        Inc(Result.DecisionBacklog);
        if (LI.Severity = isCritical) or (LI.Severity = isHigh) then
          Inc(Result.HighRiskOpen);
      end;
    end;
end;

class function TAsWishRenderService.CountCrossTreeConflicts(AFunc, AModule,
  AView, AData: TList<TSpecNode>): Integer;
var
  LAllIds: TDictionary<string, Boolean>;

  procedure ScanRefs(ANodes: TList<TSpecNode>);
  var
    LN: TSpecNode;
    LRef: string;
  begin
    if ANodes = nil then Exit;
    for LN in ANodes do
    begin
      for LRef in LN.RelatedModules do
        if not LAllIds.ContainsKey(LRef) then Inc(Result);
      for LRef in LN.RelatedViews do
        if not LAllIds.ContainsKey(LRef) then Inc(Result);
      for LRef in LN.RelatedData do
        if not LAllIds.ContainsKey(LRef) then Inc(Result);
    end;
  end;

var
  LN: TSpecNode;
begin
  Result := 0;
  LAllIds := TDictionary<string, Boolean>.Create;
  try
    if AFunc   <> nil then for LN in AFunc   do LAllIds.AddOrSetValue(LN.Id, True);
    if AModule <> nil then for LN in AModule do LAllIds.AddOrSetValue(LN.Id, True);
    if AView   <> nil then for LN in AView   do LAllIds.AddOrSetValue(LN.Id, True);
    if AData   <> nil then for LN in AData   do LAllIds.AddOrSetValue(LN.Id, True);
    ScanRefs(AFunc);
    ScanRefs(AModule);
    ScanRefs(AView);
    ScanRefs(AData);
  finally
    LAllIds.Free;
  end;
end;

procedure TAsWishRenderService.RenderVisualPreview(
  AViewNodes: TList<TSpecNode>; const AProjectName: string;
  const ARendererVersion: string);
begin
  TAsWishRenderPages.RenderVisualPreview(FBasePath, FLocale, AViewNodes, AProjectName, ARendererVersion);
end;

procedure TAsWishRenderService.RenderDifferencePage(
  const AReport: TSpecDifferenceReport; const AProjectName: string);
begin
  TAsWishDiffRenderHelper.RenderDifferencePage(FBasePath, FLocale, AReport, AProjectName);
end;

procedure TAsWishRenderService.RenderDecisionsPage(
  const ADecisions: TArray<TSpecDecision>; const AProjectName: string);
begin
  TAsWishDiffRenderHelper.RenderDecisionsPage(FBasePath, FLocale, ADecisions, AProjectName);
end;

end.
