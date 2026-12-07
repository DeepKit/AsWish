{******************************************************************************
  AsWish.Services.Render.Trees
  WO-20261207-0110 P2: render page-group extraction.
******************************************************************************}
unit AsWish.Services.Render.Trees;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  AsWish.Models;

type
  TAsWishRenderTrees = class
  private
    class function HtmlEscape(const S: string): string; static;
    class function T(const ALocale, AEn, AZh: string): string; static;
    class function YamlEscape(const S: string): string; static;
    class function PageHeader(const ALocale, ATitle: string): string; static;
    class function PageFooter: string; static;
    class function StatusBadge(const AStatus: string): string; static;
    class function ConfidenceBadge(const AConf: string): string; static;
    class function SourceLayerBadge(const ALayer: string): string; static;
    class function FogStateCssClass(AFog: AsWish.Models.TFogState): string; static;
    class function EvidenceRefHtml(const ABasePath, ARefId, ARelevance: string): string; static;
  public
    class procedure RenderTree(const ABasePath, ALocale: string; const ATreeName, ATreeTitle: string; ANodes: System.Generics.Collections.TList<AsWish.Models.TSpecNode>);
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  AsWish.Services.SpecStore;


class function TAsWishRenderTrees.HtmlEscape(const S: string): string;
begin
  Result := S
    .Replace('&', '&amp;')
    .Replace('<', '&lt;')
    .Replace('>', '&gt;')
    .Replace('"', '&quot;');
end;

class function TAsWishRenderTrees.T(const ALocale, AEn, AZh: string): string;
begin
  if ALocale = 'zh-CN' then
    Result := AZh
  else
    Result := AEn;
end;

class function TAsWishRenderTrees.YamlEscape(const S: string): string;
begin
  Result := S.Replace('\', '\\').Replace('"', '\"').Replace(#13#10, '\n').Replace(#10, '\n');
end;

class function TAsWishRenderTrees.PageHeader(const ALocale, ATitle: string): string;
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


class function TAsWishRenderTrees.PageFooter: string;
begin
  Result :=
    '<footer>' + sLineBreak +
    '  Generated by AsWish at ' +
    HtmlEscape(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + sLineBreak +
    '</footer>' + sLineBreak +
    '</body>' + sLineBreak +
    '</html>' + sLineBreak;
end;


class function TAsWishRenderTrees.StatusBadge(const AStatus: string): string;
begin
  Result := '<span class="badge badge-' + AStatus + '">' +
    TAsWishRenderTrees.HtmlEscape(AStatus) + '</span>';
end;


class function TAsWishRenderTrees.ConfidenceBadge(const AConf: string): string;
begin
  Result := '<span class="badge badge-conf-' + AConf + '">' +
    TAsWishRenderTrees.HtmlEscape(AConf) + '</span>';
end;


class function TAsWishRenderTrees.SourceLayerBadge(const ALayer: string): string;
begin
  Result := '<span class="badge badge-source">' + TAsWishRenderTrees.HtmlEscape(ALayer) + '</span>';
end;


class function TAsWishRenderTrees.FogStateCssClass(AFog: AsWish.Models.TFogState): string;
begin
  // FogStateToStr returns YAML-style 'unknown_unknowns'; CSS class slugs use
  // hyphens to match badge-fog-misty / badge-fog-foggy.
  Result := AsWish.Models.TSpecEnums.FogStateToStr(AFog).Replace('_', '-');
end;


class function TAsWishRenderTrees.EvidenceRefHtml(const ABasePath, ARefId, ARelevance: string): string;
var
  LTarget: string;
begin
  if TFile.Exists(TPath.Combine(ABasePath, 'evidence.html')) then
    LTarget := 'evidence.html#' + ARefId
  else
    LTarget := '';

  if LTarget = '' then
  begin
    Result := '<span class="trust-item trust-ref">';
    Result := Result + TAsWishRenderTrees.HtmlEscape(ARefId);
  end
  else
  begin
    Result := '<a class="trust-item trust-ref" href="' + TAsWishRenderTrees.HtmlEscape(LTarget) + '">';
    Result := Result + TAsWishRenderTrees.HtmlEscape(ARefId);
  end;
  if ARelevance <> '' then
    Result := Result + ' <span class="trust-relevance">' +
      TAsWishRenderTrees.HtmlEscape(ARelevance) + '</span>';
  if LTarget = '' then
    Result := Result + '</span>'
  else
    Result := Result + '</a>';
end;



class procedure TAsWishRenderTrees.RenderTree(const ABasePath, ALocale: string; const ATreeName, ATreeTitle: string; ANodes: System.Generics.Collections.TList<AsWish.Models.TSpecNode>);
var
  LSb: TStringBuilder;
  LNodeMap: TDictionary<string, AsWish.Models.TSpecNode>;

  procedure RenderNode(const ANodeId: string; ADepth: Integer);
  begin
    var LNode: AsWish.Models.TSpecNode;
    if not LNodeMap.TryGetValue(ANodeId, LNode) then Exit;

    var LStatus := AsWish.Models.TSpecEnums.NodeStatusToStr(LNode.Status);

    LSb.AppendLine('<li class="node node-depth-' + ADepth.ToString + '" data-node-id="' +
      TAsWishRenderTrees.HtmlEscape(LNode.Id) + '">');
    LSb.Append('<div class="node-header">');
    LSb.Append('<span class="node-title">' + TAsWishRenderTrees.HtmlEscape(LNode.Title) + '</span> ');
    LSb.Append('<span class="node-kind">' + TAsWishRenderTrees.HtmlEscape(LNode.Kind) + '</span> ');
    LSb.Append(TAsWishRenderTrees.StatusBadge(LStatus));
    LSb.Append(' <span class="badge badge-gen-' +
      AsWish.Models.TSpecEnums.GenStatusToStr(LNode.GenStatus) + '">gen:' +
      TAsWishRenderTrees.HtmlEscape(AsWish.Models.TSpecEnums.GenStatusToStr(LNode.GenStatus)) + '</span>');
    LSb.Append(' <span class="badge badge-review-' +
      AsWish.Models.TSpecEnums.ReviewStatusToStr(LNode.ReviewStatus) + '">rev:' +
      TAsWishRenderTrees.HtmlEscape(AsWish.Models.TSpecEnums.ReviewStatusToStr(LNode.ReviewStatus)) + '</span>');
    LSb.Append(' ');
    LSb.Append(TAsWishRenderTrees.ConfidenceBadge(AsWish.Models.TSpecEnums.ConfidenceToStr(LNode.Confidence)));
    LSb.Append(' ');
    LSb.Append(TAsWishRenderTrees.SourceLayerBadge(AsWish.Models.TSpecEnums.SourceLayerToStr(LNode.SourceLayer)));

    // Fog badge (only when fog_state is explicitly set and not clear)
    if LNode.HasFogState and (LNode.FogState <> AsWish.Models.fsClear) then
    begin
      var LFog := AsWish.Models.TSpecEnums.FogStateToStr(LNode.FogState);
      LSb.Append(' <span class="badge badge-fog-' + TAsWishRenderTrees.FogStateCssClass(LNode.FogState) +
        '" title="Requirement endpoint is in the fog">fog: ' +
        TAsWishRenderTrees.HtmlEscape(LFog) + '</span>');
    end;

    // Decision buttons for candidate nodes (JS Bridge writes back via WebView2 postMessage)
    if LStatus = 'candidate' then
    begin
      LSb.Append(' <span class="decision-toolbar">');
      LSb.Append('<button class="btn-confirm" data-action="node-confirm" data-node-id="' +
        TAsWishRenderTrees.HtmlEscape(LNode.Id) + '" data-node-title="' + TAsWishRenderTrees.HtmlEscape(LNode.Title) +
        '" title="Confirm this node">'#$2713' Confirm</button>');
      LSb.Append('<button class="btn-reject" data-action="node-reject" data-node-id="' +
        TAsWishRenderTrees.HtmlEscape(LNode.Id) + '" data-node-title="' + TAsWishRenderTrees.HtmlEscape(LNode.Title) +
        '" title="Reject this node">'#$2715' Reject</button>');
      LSb.Append('</span>');
    end;

    LSb.AppendLine('</div>');

    if LNode.Summary <> '' then
      LSb.AppendLine('<div class="node-summary">' + TAsWishRenderTrees.HtmlEscape(LNode.Summary) + '</div>');

    // Data-tree specific badges
    if LNode.Tree = ttData then
    begin
      if LNode.DataType <> '' then
        LSb.AppendLine('<div class="node-data-type"><span class="badge badge-data-type">' +
          TAsWishRenderTrees.HtmlEscape(LNode.DataType) + '</span></div>');
      if LNode.HasRiskScore then
        LSb.AppendLine('<div class="node-risk"><span class="badge badge-risk-' +
          AsWish.Models.TSpecEnums.RiskLevelToStr(LNode.RiskScore) + '">' +
          'risk: ' + TAsWishRenderTrees.HtmlEscape(AsWish.Models.TSpecEnums.RiskLevelToStr(LNode.RiskScore)) +
          '</span></div>');
      if LNode.Persistence <> '' then
        LSb.AppendLine('<div class="node-persistence"><span class="badge badge-persistence">' +
          TAsWishRenderTrees.HtmlEscape(LNode.Persistence) + '</span></div>');
    end;

    if Length(LNode.AcceptanceCriteria) > 0 then
    begin
      LSb.AppendLine('<details class="node-criteria"><summary>Acceptance Criteria</summary><ul>');
      for var LCrit in LNode.AcceptanceCriteria do
        LSb.AppendLine('<li>' + TAsWishRenderTrees.HtmlEscape(LCrit) + '</li>');
      LSb.AppendLine('</ul></details>');
    end;

    // Trust signals (collapsible)
    if (Length(LNode.SourceRefs) > 0) or (Length(LNode.DecisionRefs) > 0) or
      (Length(LNode.RelatedFunctions) > 0) or (Length(LNode.RelatedModules) > 0) or
      (Length(LNode.RelatedViews) > 0) or (Length(LNode.RelatedData) > 0) then
    begin
      LSb.AppendLine('<details class="trust-signals"><summary>Trust Signals</summary>');
      LSb.AppendLine('<div class="trust-signal-body">');

      // Evidence sources
      if Length(LNode.SourceRefs) > 0 then
      begin
        LSb.AppendLine('<div class="trust-section"><strong>Evidence:</strong>');
        for var LRef in LNode.SourceRefs do
          LSb.AppendLine(TAsWishRenderTrees.EvidenceRefHtml(ABasePath, LRef.RefId, LRef.Relevance));
        LSb.AppendLine('</div>');
      end;

      // Cross-tree references
      var LHasCross := False;
      if Length(LNode.RelatedFunctions) > 0 then begin LHasCross := True;
        LSb.AppendLine('<div class="trust-section"><strong>Functions:</strong>');
        for var LRef in LNode.RelatedFunctions do
          LSb.Append('<span class="trust-item trust-func">' + TAsWishRenderTrees.HtmlEscape(LRef) + '</span>');
        LSb.AppendLine('</div>');
      end;
      if Length(LNode.RelatedModules) > 0 then begin
        LSb.AppendLine('<div class="trust-section"><strong>Modules:</strong>');
        for var LRef in LNode.RelatedModules do
          LSb.Append('<span class="trust-item trust-mod">' + TAsWishRenderTrees.HtmlEscape(LRef) + '</span>');
        LSb.AppendLine('</div>');
      end;
      if Length(LNode.RelatedViews) > 0 then begin
        LSb.AppendLine('<div class="trust-section"><strong>Views:</strong>');
        for var LRef in LNode.RelatedViews do
          LSb.Append('<span class="trust-item trust-view">' + TAsWishRenderTrees.HtmlEscape(LRef) + '</span>');
        LSb.AppendLine('</div>');
      end;
      if Length(LNode.RelatedData) > 0 then begin
        LSb.AppendLine('<div class="trust-section"><strong>Data:</strong>');
        for var LRef in LNode.RelatedData do
          LSb.Append('<span class="trust-item trust-data">' + TAsWishRenderTrees.HtmlEscape(LRef) + '</span>');
        LSb.AppendLine('</div>');
      end;

      // Decision history
      if Length(LNode.DecisionRefs) > 0 then
      begin
        LSb.AppendLine('<div class="trust-section"><strong>Decisions:</strong>');
        for var LRef in LNode.DecisionRefs do
          LSb.Append('<span class="trust-item trust-dec">' + TAsWishRenderTrees.HtmlEscape(LRef) + '</span>');
        LSb.AppendLine('</div>');
      end;

      LSb.AppendLine('</div></details>');
    end;

    if Length(LNode.Children) > 0 then
    begin
      LSb.AppendLine('<ul class="node-children">');
      for var LChildId in LNode.Children do
        RenderNode(LChildId, ADepth + 1);
      LSb.AppendLine('</ul>');
    end;

    LSb.AppendLine('</li>');
  end;

begin
  LSb := TStringBuilder.Create;
  LNodeMap := TDictionary<string, AsWish.Models.TSpecNode>.Create;
  try
    for var LNode in ANodes do
      LNodeMap.AddOrSetValue(LNode.Id, LNode);

    // Localize the tree page title by file key (function-tree/module-tree/...)
    var LTitle := ATreeTitle;
    if ALocale = 'zh-CN' then
    begin
      if ATreeName = 'function-tree' then LTitle := '功能树'
      else if ATreeName = 'module-tree' then LTitle := '模块树'
      else if ATreeName = 'view-tree' then LTitle := '界面树'
      else if ATreeName = 'data-tree' then LTitle := '数据树';
    end;
    LSb.Append(TAsWishRenderTrees.PageHeader(ALocale, LTitle));

    // Tree-specific styles
    LSb.AppendLine('<style>');
    LSb.AppendLine('  .node { list-style: none; margin: 0.5em 0; }');
    LSb.AppendLine('  .node-header { padding: 0.4em; border-radius: 4px;');
    LSb.AppendLine('                 background: #f8f9fa; cursor: pointer; }');
    LSb.AppendLine('  .node-header:hover { background: #e9ecef; }');
    LSb.AppendLine('  .node-title { font-weight: 600; }');
    LSb.AppendLine('  .node-kind { color: #6c757d; font-size: 0.9em; font-style: italic; }');
    LSb.AppendLine('  .node-summary { padding: 0.3em 0.4em; color: #495057; font-size: 0.95em; }');
    LSb.AppendLine('  .node-children { padding-left: 1.5em; border-left: 2px solid #dee2e6; }');
    LSb.AppendLine('  .badge-candidate { background: #fff3cd; color: #856404; }');
    LSb.AppendLine('  .badge-confirmed { background: #d4edda; color: #155724; }');
    LSb.AppendLine('  .badge-uncertain { background: #f8d7da; color: #721c24; }');
    LSb.AppendLine('  .badge-rejected { background: #d6d8db; color: #383d41; }');
    LSb.AppendLine('  .badge-superseded { background: #d6d8db; color: #383d41; }');
    LSb.AppendLine('  .badge-conf-low { background: #f8d7da; color: #721c24; }');
    LSb.AppendLine('  .badge-conf-medium { background: #fff3cd; color: #856404; }');
    LSb.AppendLine('  .badge-conf-high { background: #d4edda; color: #155724; }');
    LSb.AppendLine('  .badge-fog-misty { background: #fff3cd; color: #856404; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-fog-foggy { background: #ffe0b2; color: #e65100; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-fog-unknown-unknowns { background: #455a64; color: #fff; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-source { background: #cce5ff; color: #004085; font-size: 0.8em; }');
    LSb.AppendLine('  .badge-gen-draft { background: #e2e3e5; color: #383d41; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-gen-generated { background: #cce5ff; color: #004085; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-gen-confirmed { background: #d4edda; color: #155724; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-gen-skipped { background: #d6d8db; color: #6c757d; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-review-unreviewed { background: #e2e3e5; color: #383d41; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-review-accepted { background: #d4edda; color: #155724; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-review-rejected { background: #f8d7da; color: #721c24; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-review-deferred { background: #fff3cd; color: #856404; font-size: 0.75em; }');
    LSb.AppendLine('  .badge-data-type { background: #e2d9f3; color: #4a2d8a; font-size: 0.8em; }');
    LSb.AppendLine('  .badge-risk-low { background: #d4edda; color: #155724; font-size: 0.8em; }');
    LSb.AppendLine('  .badge-risk-medium { background: #fff3cd; color: #856404; font-size: 0.8em; }');
    LSb.AppendLine('  .badge-risk-high { background: #f8d7da; color: #721c24; font-size: 0.8em; }');
    LSb.AppendLine('  .badge-risk-critical { background: #721c24; color: #fff; font-size: 0.8em; }');
    LSb.AppendLine('  .badge-persistence { background: #d1ecf1; color: #0c5460; font-size: 0.8em; }');
    LSb.AppendLine('  details summary { cursor: pointer; color: #4a90e2; padding: 0.3em 0.4em; }');
    LSb.AppendLine('  .decision-toolbar { margin-left: 0.5em; }');
    LSb.AppendLine('  .decision-toolbar button { font-size: 0.8em; margin-left: 0.25em;');
    LSb.AppendLine('    padding: 0.15em 0.5em; border: 1px solid #ced4da; border-radius: 3px;');
    LSb.AppendLine('    background: #fff; cursor: pointer; }');
    LSb.AppendLine('  .decision-toolbar .btn-confirm { color: #155724; border-color: #c3e6cb; }');
    LSb.AppendLine('  .decision-toolbar .btn-confirm:hover { background: #d4edda; }');
    LSb.AppendLine('  .decision-toolbar .btn-reject { color: #721c24; border-color: #f5c6cb; }');
    LSb.AppendLine('  .decision-toolbar .btn-reject:hover { background: #f8d7da; }');
    LSb.AppendLine('  .decision-toolbar button.posted { opacity: 0.5; cursor: default; }');
    LSb.AppendLine('  .trust-signals summary { cursor: pointer; color: #6c757d; font-size: 0.85em;');
    LSb.AppendLine('    padding: 0.2em 0.4em; border-top: 1px solid #dee2e6; margin-top: 0.3em; }');
    LSb.AppendLine('  .trust-signal-body { padding: 0.4em; font-size: 0.9em; }');
    LSb.AppendLine('  .trust-section { margin: 0.3em 0; }');
    LSb.AppendLine('  .trust-section strong { color: #495057; font-size: 0.85em; }');
    LSb.AppendLine('  .trust-item { display: inline-block; margin: 0.1em 0.3em;');
    LSb.AppendLine('    padding: 0.1em 0.4em; border-radius: 3px; font-size: 0.85em; }');
    LSb.AppendLine('  .trust-ref { background: #d1ecf1; color: #0c5460; text-decoration: none; }');
    LSb.AppendLine('  .trust-func { background: #d4edda; color: #155724; }');
    LSb.AppendLine('  .trust-mod { background: #cce5ff; color: #004085; }');
    LSb.AppendLine('  .trust-view { background: #fff3cd; color: #856404; }');
    LSb.AppendLine('  .trust-data { background: #e2d9f3; color: #4a2d8a; }');
    LSb.AppendLine('  .trust-dec { background: #f5d0e8; color: #8b4572; }');
    LSb.AppendLine('  .trust-relevance { color: #6c757d; font-size: 0.9em; }');
    LSb.AppendLine('</style>');

    LSb.AppendLine('<h1>' + TAsWishRenderTrees.HtmlEscape(LTitle) + '</h1>');
    LSb.AppendLine('<p><a href="index.html">'#$2190' Back to index</a></p>');

    if ANodes.Count = 0 then
      LSb.AppendLine('<p><em>This tree is empty. Run LLM generation to populate.</em></p>')
    else
    begin
      LSb.AppendLine('<ul class="tree-root" style="padding-left: 0;">');
      // Render roots first (no parent_id)
      for var LRoot in ANodes do
        if LRoot.ParentId = '' then
          RenderNode(LRoot.Id, 0);
      LSb.AppendLine('</ul>');
    end;

    // JS Bridge: forward decision-button clicks to the WebView2 host.
    // Falls back to a no-op (with visible warning) when opened in a regular browser.
    LSb.AppendLine('<script>');
    LSb.AppendLine('(function() {');
    LSb.AppendLine('  var hasBridge = !!(window.chrome && window.chrome.webview && window.chrome.webview.postMessage);');
    LSb.AppendLine('  document.addEventListener("click", function(e) {');
    LSb.AppendLine('    var t = e.target;');
    LSb.AppendLine('    if (!(t instanceof HTMLElement)) return;');
    LSb.AppendLine('    var action = t.getAttribute("data-action");');
    LSb.AppendLine('    if (!action) return;');
    LSb.AppendLine('    if (t.classList.contains("posted")) return;');
    LSb.AppendLine('    var msg = {');
    LSb.AppendLine('      action: action,');
    LSb.AppendLine('      node_id: t.getAttribute("data-node-id") || "",');
    LSb.AppendLine('      node_title: t.getAttribute("data-node-title") || ""');
    LSb.AppendLine('    };');
    LSb.AppendLine('    if (hasBridge) {');
    LSb.AppendLine('      try { window.chrome.webview.postMessage(JSON.stringify(msg)); }');
    LSb.AppendLine('      catch (err) { console.error("AsWish bridge:", err); return; }');
    LSb.AppendLine('      t.classList.add("posted");');
    LSb.AppendLine('      t.textContent = (action === "node-confirm" ? "'#$2713' posted" : "'#$2715' posted");');
    LSb.AppendLine('    } else {');
    LSb.AppendLine('      alert("AsWish bridge unavailable. Open this page inside AsWish to record decisions.");');
    LSb.AppendLine('    }');
    LSb.AppendLine('  });');
    LSb.AppendLine('})();');
    LSb.AppendLine('</script>');

    LSb.Append(PageFooter);

    TAsWishStoreService.AtomicWriteTextFile(TPath.Combine(ABasePath, ATreeName + '.html'),
      LSb.ToString);
  finally
    LSb.Free;
    LNodeMap.Free;
  end;
end;

end.
