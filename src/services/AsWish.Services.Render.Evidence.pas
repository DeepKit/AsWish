{******************************************************************************
  AsWish.Services.Render.Evidence
  WO-20261207-0110 P2: render page-group extraction.
******************************************************************************}
unit AsWish.Services.Render.Evidence;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  AsWish.Models,
  AsWish.Services.SpecStore;

type
  TAsWishRenderEvidence = class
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
    class function CountCrossTreeConflicts(AFunc, AModule, AView, AData: TList<TSpecNode>): Integer; static;
  public
    class procedure RenderEvidencePage(const ABasePath, ALocale: string; AEvidence: System.Generics.Collections.TList<TSpecEvidence>; const AProjectName: string);
    class procedure RenderProblemsPage(const ABasePath, ALocale: string; AFuncNodes, AModuleNodes, AViewNodes, ADataNodes: TList<TSpecNode>; AIssues: TList<TSpecIssue>);
    class procedure RenderBundlesPage(const ABasePath, ALocale: string; ABundles: TList<TSemanticBundle>; AFuncNodes, AModuleNodes, AViewNodes, ADataNodes: TList<TSpecNode>);
    class procedure RenderNodeDetail(const ABasePath, ALocale: string; const ANode: TSpecNode);
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.Generics.Defaults;


class function TAsWishRenderEvidence.HtmlEscape(const S: string): string;
begin
  Result := S
    .Replace('&', '&amp;')
    .Replace('<', '&lt;')
    .Replace('>', '&gt;')
    .Replace('"', '&quot;');
end;

class function TAsWishRenderEvidence.T(const ALocale, AEn, AZh: string): string;
begin
  if ALocale = 'zh-CN' then
    Result := AZh
  else
    Result := AEn;
end;

class function TAsWishRenderEvidence.YamlEscape(const S: string): string;
begin
  Result := S.Replace('\', '\\').Replace('"', '\"').Replace(#13#10, '\n').Replace(#10, '\n');
end;

class function TAsWishRenderEvidence.PageHeader(const ALocale, ATitle: string): string;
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


class function TAsWishRenderEvidence.PageFooter: string;
begin
  Result :=
    '<footer>' + sLineBreak +
    '  Generated by AsWish at ' +
    HtmlEscape(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + sLineBreak +
    '</footer>' + sLineBreak +
    '</body>' + sLineBreak +
    '</html>' + sLineBreak;
end;


class function TAsWishRenderEvidence.StatusBadge(const AStatus: string): string;
begin
  Result := '<span class="badge badge-' + AStatus + '">' +
    TAsWishRenderEvidence.HtmlEscape(AStatus) + '</span>';
end;


class function TAsWishRenderEvidence.ConfidenceBadge(const AConf: string): string;
begin
  Result := '<span class="badge badge-conf-' + AConf + '">' +
    TAsWishRenderEvidence.HtmlEscape(AConf) + '</span>';
end;


class function TAsWishRenderEvidence.SourceLayerBadge(const ALayer: string): string;
begin
  Result := '<span class="badge badge-source">' + TAsWishRenderEvidence.HtmlEscape(ALayer) + '</span>';
end;


class function TAsWishRenderEvidence.FogStateCssClass(AFog: AsWish.Models.TFogState): string;
begin
  // FogStateToStr returns YAML-style 'unknown_unknowns'; CSS class slugs use
  // hyphens to match badge-fog-misty / badge-fog-foggy.
  Result := AsWish.Models.TSpecEnums.FogStateToStr(AFog).Replace('_', '-');
end;


class function TAsWishRenderEvidence.CountCrossTreeConflicts(AFunc, AModule,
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

class function TAsWishRenderEvidence.EvidenceRefHtml(const ABasePath, ARefId, ARelevance: string): string;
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
    Result := Result + TAsWishRenderEvidence.HtmlEscape(ARefId);
  end
  else
  begin
    Result := '<a class="trust-item trust-ref" href="' + TAsWishRenderEvidence.HtmlEscape(LTarget) + '">';
    Result := Result + TAsWishRenderEvidence.HtmlEscape(ARefId);
  end;
  if ARelevance <> '' then
    Result := Result + ' <span class="trust-relevance">' +
      TAsWishRenderEvidence.HtmlEscape(ARelevance) + '</span>';
  if LTarget = '' then
    Result := Result + '</span>'
  else
    Result := Result + '</a>';
end;



class procedure TAsWishRenderEvidence.RenderEvidencePage(const ABasePath, ALocale: string; AEvidence: System.Generics.Collections.TList<TSpecEvidence>; const AProjectName: string);
var
  LSb: TStringBuilder;
  LCount, LStaleCount: Integer;
  LEv: TSpecEvidence;
begin
  LCount := 0;
  LStaleCount := 0;
  if AEvidence <> nil then
  begin
    LCount := AEvidence.Count;
    for LEv in AEvidence do
      if LEv.IsStale then
        Inc(LStaleCount);
  end;

  LSb := TStringBuilder.Create;
  try
    LSb.Append(TAsWishRenderEvidence.PageHeader(ALocale, TAsWishRenderEvidence.T(ALocale, 'Evidence', '证据台账')));
    if AProjectName <> '' then
      LSb.AppendLine('<p><span class="badge badge-doc">' +
        TAsWishRenderEvidence.HtmlEscape(AProjectName) + '</span></p>');
    LSb.AppendLine('<h1>' + TAsWishRenderEvidence.T(ALocale, 'Evidence', '证据台账') + '</h1>');
    LSb.AppendLine('<p><a href="index.html">'#$2190' ' +
      TAsWishRenderEvidence.T(ALocale, 'Back to index', '返回索引') + '</a></p>');
    LSb.AppendLine('<p>' + TAsWishRenderEvidence.T(ALocale, 'Every evidence id shown in a tree page resolves here. ' +
      'One row is one source excerpt the spec claim rests on.',
      '树页面里显示的每个证据编号都能在这里查到。一行就是一条规格主张所依赖的源码摘录。') +
      '</p>');
    LSb.AppendLine('<div class="stat"><strong>' + LCount.ToString + '</strong>' +
      TAsWishRenderEvidence.T(ALocale, 'Evidence entries', '证据条目') + '</div>');
    LSb.AppendLine('<div class="stat"><strong>' + LStaleCount.ToString + '</strong>' +
      TAsWishRenderEvidence.T(ALocale, 'Stale entries', '过期条目') +
      '<small style="display:block;color:#6c757d;">' +
      TAsWishRenderEvidence.T(ALocale, 'The referenced file changed or could not be read.',
        '被引用的文件已变更或无法读取。') + '</small></div>');

    if LCount = 0 then
    begin
      LSb.AppendLine('<p><em>' + TAsWishRenderEvidence.T(ALocale, 'No evidence has been collected yet. ' +
        'Run the evidence collector after freezing an accepted baseline.',
        '尚未收集证据。请在冻结已接受的基线之后运行证据收集。') + '</em></p>');
    end
    else
    begin
      LSb.AppendLine('<table class="changes-table">');
      LSb.AppendLine('  <thead><tr>');
      LSb.AppendLine('    <th>' + TAsWishRenderEvidence.T(ALocale, 'ID', '编号') + '</th>');
      LSb.AppendLine('    <th>' + TAsWishRenderEvidence.T(ALocale, 'Layer', '层') + '</th>');
      LSb.AppendLine('    <th>' + TAsWishRenderEvidence.T(ALocale, 'Confidence', '置信度') + '</th>');
      LSb.AppendLine('    <th>' + TAsWishRenderEvidence.T(ALocale, 'Path', '路径') + '</th>');
      LSb.AppendLine('    <th>' + TAsWishRenderEvidence.T(ALocale, 'Lines', '行号') + '</th>');
      LSb.AppendLine('    <th>' + TAsWishRenderEvidence.T(ALocale, 'Referenced by', '被引用') + '</th>');
      LSb.AppendLine('  </tr></thead>');
      LSb.AppendLine('  <tbody>');
      for LEv in AEvidence do
      begin
        LSb.AppendLine('  <tr id="' + TAsWishRenderEvidence.HtmlEscape(LEv.Id) + '">');
        LSb.AppendLine('    <td><code>' + TAsWishRenderEvidence.HtmlEscape(LEv.Id) + '</code></td>');
        LSb.AppendLine('    <td>' + TAsWishRenderEvidence.HtmlEscape(
          AsWish.Models.TSpecEnums.SourceLayerToStr(LEv.SourceLayer)) + '</td>');
        LSb.AppendLine('    <td>' + TAsWishRenderEvidence.ConfidenceBadge(
          AsWish.Models.TSpecEnums.ConfidenceToStr(LEv.Confidence)) + '</td>');
        LSb.AppendLine('    <td><code>' + TAsWishRenderEvidence.HtmlEscape(LEv.Path) + '</code></td>');
        LSb.AppendLine('    <td>' + TAsWishRenderEvidence.HtmlEscape(LEv.Lines) + '</td>');
        LSb.AppendLine('    <td>' + TAsWishRenderEvidence.HtmlEscape(
          string.Join(', ', LEv.ReferencedBy)) + '</td>');
        LSb.AppendLine('  </tr>');
        if LEv.Excerpt <> '' then
        begin
          LSb.AppendLine('  <tr>');
          LSb.AppendLine('    <td colspan="6">');
          LSb.AppendLine('      <details><summary>' +
            TAsWishRenderEvidence.T(ALocale, 'Excerpt', '摘录') + '</summary><pre>' +
            TAsWishRenderEvidence.HtmlEscape(LEv.Excerpt) + '</pre></details>');
          LSb.AppendLine('    </td>');
          LSb.AppendLine('  </tr>');
        end;
        if LEv.Note <> '' then
        begin
          LSb.AppendLine('  <tr>');
          LSb.AppendLine('    <td colspan="6"><em>' + TAsWishRenderEvidence.HtmlEscape(LEv.Note) + '</em></td>');
          LSb.AppendLine('  </tr>');
        end;
      end;
      LSb.AppendLine('  </tbody>');
      LSb.AppendLine('</table>');
    end;

    LSb.Append(PageFooter);
    TAsWishStoreService.AtomicWriteTextFile(TPath.Combine(ABasePath, 'evidence.html'),
      LSb.ToString);
  finally
    LSb.Free;
  end;
end;

class procedure TAsWishRenderEvidence.RenderProblemsPage(const ABasePath, ALocale: string; AFuncNodes, AModuleNodes, AViewNodes, ADataNodes: TList<TSpecNode>; AIssues: TList<TSpecIssue>);
var
  LSb: TStringBuilder;
  LAllIds: TDictionary<string, Boolean>;

  procedure ScanNodes(const ATreeLabel: string; ANodes: TList<TSpecNode>);
  begin
    if ANodes = nil then Exit;
    for var LNode in ANodes do
    begin
      // Low confidence
      if LNode.Confidence = clLow then
        LSb.AppendLine('<li class="problem problem-low-confidence">' +
          '<span class="badge badge-conf-low">' + TAsWishRenderEvidence.T(ALocale, 'low confidence', '低置信度') + '</span> ' +
          TAsWishRenderEvidence.HtmlEscape(LNode.Title) +
          ' <span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</span>' +
          ' <code>' + TAsWishRenderEvidence.HtmlEscape(LNode.Id) + '</code>' +
          '</li>');

      // No evidence (no source_refs and not generated/confirmed)
      if (Length(LNode.SourceRefs) = 0)
        and (LNode.GenStatus in [gsDraft, gsGenerated])
        and (LNode.SourceLayer = slAiInferred) then
        LSb.AppendLine('<li class="problem problem-no-evidence">' +
          '<span class="badge badge-prob-no-evidence">' + TAsWishRenderEvidence.T(ALocale, 'no evidence', '无证据') + '</span> ' +
          TAsWishRenderEvidence.HtmlEscape(LNode.Title) +
          ' <span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</span>' +
          ' <code>' + TAsWishRenderEvidence.HtmlEscape(LNode.Id) + '</code>' +
          '</li>');

      // Candidate/unreviewed node (needs human review)
      if (LNode.Status = nsCandidate) and (LNode.ReviewStatus = rsUnreviewed) then
        LSb.AppendLine('<li class="problem problem-unreviewed">' +
          '<span class="badge badge-prob-unreviewed">' + TAsWishRenderEvidence.T(ALocale, 'unreviewed', '未审阅') + '</span> ' +
          TAsWishRenderEvidence.HtmlEscape(LNode.Title) +
          ' <span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</span>' +
          ' <code>' + TAsWishRenderEvidence.HtmlEscape(LNode.Id) + '</code>' +
          '</li>');

      // Uncertain node
      if LNode.Status = nsUncertain then
        LSb.AppendLine('<li class="problem problem-uncertain">' +
          '<span class="badge badge-uncertain">' + TAsWishRenderEvidence.T(ALocale, 'uncertain', '不确定') + '</span> ' +
          TAsWishRenderEvidence.HtmlEscape(LNode.Title) +
          ' <span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</span>' +
          ' <code>' + TAsWishRenderEvidence.HtmlEscape(LNode.Id) + '</code>' +
          '</li>');

      // Fog: node whose requirement endpoint is in the fog (foggy or unknown_unknowns)
      if LNode.HasFogState and (LNode.FogState in [
        AsWish.Models.fsFoggy, AsWish.Models.fsUnknownUnknowns]) then
      begin
        var LFog := AsWish.Models.TSpecEnums.FogStateToStr(LNode.FogState);
        LSb.AppendLine('<li class="problem problem-fog">' +
          '<span class="badge badge-fog-' + TAsWishRenderEvidence.FogStateCssClass(LNode.FogState) + '">fog: ' + TAsWishRenderEvidence.HtmlEscape(LFog) + '</span> ' +
          TAsWishRenderEvidence.HtmlEscape(LNode.Title) +
          ' <a href="#fog-map" class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</a>' +
          ' <code>' + TAsWishRenderEvidence.HtmlEscape(LNode.Id) + '</code>' +
          '</li>');
      end;

      // Orphan: has parent_id but parent not found in any tree
      if LNode.ParentId <> '' then
      begin
        var LFound := False;
        for var LN in AFuncNodes do
          if LN.Id = LNode.ParentId then begin LFound := True; Break; end;
        if not LFound then
          for var LN in AModuleNodes do
            if LN.Id = LNode.ParentId then begin LFound := True; Break; end;
        if not LFound then
          for var LN in AViewNodes do
            if LN.Id = LNode.ParentId then begin LFound := True; Break; end;
        if not LFound then
          for var LN in ADataNodes do
            if LN.Id = LNode.ParentId then begin LFound := True; Break; end;
        if not LFound then
          LSb.AppendLine('<li class="problem problem-orphan">' +
            '<span class="badge badge-prob-orphan">' + TAsWishRenderEvidence.T(ALocale, 'orphan', '孤立') + '</span> ' +
            TAsWishRenderEvidence.HtmlEscape(LNode.Title) +
            ' — parent <code>' + TAsWishRenderEvidence.HtmlEscape(LNode.ParentId) + '</code> not found' +
            ' <span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</span>' +
            '</li>');
      end;
    end;
  end;

  procedure CheckNodeRefs(const ATreeLabel: string; ANodes: TList<TSpecNode>);
  begin
    if ANodes = nil then Exit;
    for var LN in ANodes do
    begin
      for var LRef in LN.RelatedFunctions do
        if (LAllIds <> nil) and not LAllIds.ContainsKey(LRef) then
          LSb.AppendLine('<li class="problem problem-orphan">' +
            '<span class="badge badge-prob-orphan">' + TAsWishRenderEvidence.T(ALocale, 'broken ref', '断裂引用') + '</span> ' +
            TAsWishRenderEvidence.HtmlEscape(LN.Title) + ' '#8594' func <code>' + TAsWishRenderEvidence.HtmlEscape(LRef) + '</code> (not found)' +
            ' <span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</span></li>');
      for var LRef in LN.RelatedModules do
        if (LAllIds <> nil) and not LAllIds.ContainsKey(LRef) then
          LSb.AppendLine('<li class="problem problem-orphan">' +
            '<span class="badge badge-prob-orphan">' + TAsWishRenderEvidence.T(ALocale, 'broken ref', '断裂引用') + '</span> ' +
            TAsWishRenderEvidence.HtmlEscape(LN.Title) + ' '#8594' mod <code>' + TAsWishRenderEvidence.HtmlEscape(LRef) + '</code> (not found)' +
            ' <span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</span></li>');
      for var LRef in LN.RelatedViews do
        if (LAllIds <> nil) and not LAllIds.ContainsKey(LRef) then
          LSb.AppendLine('<li class="problem problem-orphan">' +
            '<span class="badge badge-prob-orphan">' + TAsWishRenderEvidence.T(ALocale, 'broken ref', '断裂引用') + '</span> ' +
            TAsWishRenderEvidence.HtmlEscape(LN.Title) + ' '#8594' view <code>' + TAsWishRenderEvidence.HtmlEscape(LRef) + '</code> (not found)' +
            ' <span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</span></li>');
      for var LRef in LN.RelatedData do
        if (LAllIds <> nil) and not LAllIds.ContainsKey(LRef) then
          LSb.AppendLine('<li class="problem problem-orphan">' +
            '<span class="badge badge-prob-orphan">' + TAsWishRenderEvidence.T(ALocale, 'broken ref', '断裂引用') + '</span> ' +
            TAsWishRenderEvidence.HtmlEscape(LN.Title) + ' '#8594' data <code>' + TAsWishRenderEvidence.HtmlEscape(LRef) + '</code> (not found)' +
            ' <span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ATreeLabel) + ')</span></li>');
    end;
  end;

  // Emit nodes whose fog_state equals AFogTarget into the current Fog Map group.
  // Captures LSb, LFoundAny, LHasFog from the enclosing scope.
  procedure EmitFogNodes(const ALabel: string; ANodes: TList<TSpecNode>;
    AFogTarget: AsWish.Models.TFogState; var LFoundAny, LHasFogOut: Boolean);
  begin
    if ANodes = nil then Exit;
    for var LN in ANodes do
      if LN.HasFogState and (LN.FogState = AFogTarget) then
      begin
        LFoundAny := True;
        LHasFogOut := True;
        LSb.AppendLine('<div class="fog-node">' +
          '<span class="problem-tree">(' + TAsWishRenderEvidence.HtmlEscape(ALabel) + ')</span> ' +
          TAsWishRenderEvidence.HtmlEscape(LN.Title) + ' <code>' + TAsWishRenderEvidence.HtmlEscape(LN.Id) + '</code>' +
          ' <button class="btn-ticket" data-action="ticket-create"' +
          ' data-node-id="' + TAsWishRenderEvidence.HtmlEscape(LN.Id) + '"' +
          ' data-node-title="' + TAsWishRenderEvidence.HtmlEscape(LN.Title) + '">＋ ' + TAsWishRenderEvidence.T(ALocale, 'ticket', '开票') + '</button></div>');
      end;
  end;

begin
  LSb := TStringBuilder.Create;
  LAllIds := nil;
  try
    LSb.Append(TAsWishRenderEvidence.PageHeader(ALocale, TAsWishRenderEvidence.T(ALocale, 'Problems', '问题')));

    LSb.AppendLine('<style>');
    LSb.AppendLine('  .problem { list-style: none; padding: 0.4em 0.6em; margin: 0.3em 0;' +
      ' border-radius: 4px; border-left: 3px solid #dc3545; background: #fff5f5; }');
    LSb.AppendLine('  .problem-low-confidence { border-left-color: #ffc107; background: #fffdf5; }');
    LSb.AppendLine('  .problem-no-evidence { border-left-color: #17a2b8; background: #f5fdff; }');
    LSb.AppendLine('  .problem-unreviewed { border-left-color: #6c757d; background: #f8f9fa; }');
    LSb.AppendLine('  .problem-uncertain { border-left-color: #dc3545; background: #fff5f5; }');
    LSb.AppendLine('  .problem-orphan { border-left-color: #e83e8c; background: #fdf5ff; }');
    LSb.AppendLine('  .problem-fog { border-left-color: #e65100; background: #fff8f0; }');
    LSb.AppendLine('  .problem-tree { color: #6c757d; font-size: 0.85em; }');
    LSb.AppendLine('  .problem code { font-size: 0.85em; color: #495057; }');
    LSb.AppendLine('  .badge-prob-no-evidence { background: #d1ecf1; color: #0c5460; }');
    LSb.AppendLine('  .badge-prob-unreviewed { background: #e2e3e5; color: #383d41; }');
    LSb.AppendLine('  .badge-prob-orphan { background: #f5d0e8; color: #8b4572; }');
    LSb.AppendLine('  .badge-fog-misty { background: #fff3cd; color: #856404; font-size: 0.8em; }');
    LSb.AppendLine('  .badge-fog-foggy { background: #ffe0b2; color: #e65100; font-size: 0.8em; }');
    LSb.AppendLine('  .badge-fog-unknown-unknowns { background: #455a64; color: #fff; font-size: 0.8em; }');
    LSb.AppendLine('  .fog-group { margin: 0.5em 0; }');
    LSb.AppendLine('  .fog-group-title { font-weight: 600; color: #495057; margin-bottom: 0.3em; }');
    LSb.AppendLine('  .fog-node { padding: 0.3em 0.6em; margin: 0.2em 0; border-radius: 3px; background: #f8f9fa; }');
    LSb.AppendLine('  .ticket { padding: 0.4em 0.6em; margin: 0.3em 0; border-radius: 4px;' +
      ' border-left: 3px solid #4a90e2; background: #f0f4f8; }');
    LSb.AppendLine('  .ticket code { font-size: 0.85em; color: #495057; }');
    LSb.AppendLine('  .btn-ticket { font-size: 0.8em; margin-left: 0.5em; cursor: pointer;' +
      ' background: #e3f2fd; border: 1px solid #90caf9; color: #1565c0; border-radius: 3px; }');
    LSb.AppendLine('  .btn-ticket:hover { background: #bbdefb; }');
    LSb.AppendLine('  .ticket-meta { color: #6c757d; font-size: 0.85em; margin-left: 0.5em; }');
    LSb.AppendLine('  .prob-section { margin-top: 1.5em; }');
    LSb.AppendLine('  .prob-summary { display: inline-block; margin: 0.5em 1em 0.5em 0;' +
      ' padding: 0.5em 1em; background: #f0f4f8; border-left: 3px solid #4a90e2; }');
    LSb.AppendLine('  .prob-summary strong { display: block; font-size: 1.5em; color: #4a90e2; }');
    LSb.AppendLine('</style>');

    LSb.AppendLine('<h1>' + TAsWishRenderEvidence.T(ALocale, 'Problems', '问题') + '</h1>');
    LSb.AppendLine('<p><a href="index.html">'#$2190' ' +
      TAsWishRenderEvidence.T(ALocale, 'Back to index', '返回索引') + '</a></p>');

    // Summary
    LSb.AppendLine('<h2>' + TAsWishRenderEvidence.T(ALocale, 'Summary', '汇总') + '</h2>');
    var LFC: Integer := 0; if AFuncNodes <> nil then LFC := AFuncNodes.Count;
    var LMC: Integer := 0; if AModuleNodes <> nil then LMC := AModuleNodes.Count;
    var LVC: Integer := 0; if AViewNodes <> nil then LVC := AViewNodes.Count;
    var LDC: Integer := 0; if ADataNodes <> nil then LDC := ADataNodes.Count;
    LSb.AppendLine('<div class="prob-summary"><strong>' + LFC.ToString +
      '</strong>' + TAsWishRenderEvidence.T(ALocale, 'Function nodes', '功能节点') + '</div>');
    LSb.AppendLine('<div class="prob-summary"><strong>' + LMC.ToString +
      '</strong>' + TAsWishRenderEvidence.T(ALocale, 'Module nodes', '模块节点') + '</div>');
    LSb.AppendLine('<div class="prob-summary"><strong>' + LVC.ToString +
      '</strong>' + TAsWishRenderEvidence.T(ALocale, 'View nodes', '界面节点') + '</div>');
    LSb.AppendLine('<div class="prob-summary"><strong>' + LDC.ToString +
      '</strong>' + TAsWishRenderEvidence.T(ALocale, 'Data nodes', '数据节点') + '</div>');

    // Problem list
    LSb.AppendLine('<h2>' + TAsWishRenderEvidence.T(ALocale, 'Issues', '问题列表') + '</h2>');
    LSb.AppendLine('<ul style="padding-left: 0;">');
    ScanNodes(TAsWishRenderEvidence.T(ALocale, 'Function', '功能'), AFuncNodes);
    ScanNodes(TAsWishRenderEvidence.T(ALocale, 'Module', '模块'), AModuleNodes);
    ScanNodes(TAsWishRenderEvidence.T(ALocale, 'View', '界面'), AViewNodes);
    ScanNodes(TAsWishRenderEvidence.T(ALocale, 'Data', '数据'), ADataNodes);
    LSb.AppendLine('</ul>');

    // Cross-tree consistency: detect broken cross-tree references
    LSb.AppendLine('<h2>Cross-Tree Consistency</h2>');
    // 总数复用共享 helper（DRY，与 index.html 看板一致）
    LSb.AppendLine('<p>跨树断引用共 ' +
      CountCrossTreeConflicts(AFuncNodes, AModuleNodes, AViewNodes, ADataNodes).ToString +
      ' 处：</p>');
    LAllIds := TDictionary<string, Boolean>.Create;
    try
      if AFuncNodes <> nil then for var LN in AFuncNodes do LAllIds.AddOrSetValue(LN.Id, True);
      if AModuleNodes <> nil then for var LN in AModuleNodes do LAllIds.AddOrSetValue(LN.Id, True);
      if AViewNodes <> nil then for var LN in AViewNodes do LAllIds.AddOrSetValue(LN.Id, True);
      if ADataNodes <> nil then for var LN in ADataNodes do LAllIds.AddOrSetValue(LN.Id, True);

      LSb.AppendLine('<ul style="padding-left: 0;">');
      CheckNodeRefs(TAsWishRenderEvidence.T(ALocale, 'Function', '功能'), AFuncNodes);
      CheckNodeRefs(TAsWishRenderEvidence.T(ALocale, 'Module', '模块'), AModuleNodes);
      CheckNodeRefs(TAsWishRenderEvidence.T(ALocale, 'View', '界面'), AViewNodes);
      CheckNodeRefs(TAsWishRenderEvidence.T(ALocale, 'Data', '数据'), ADataNodes);
      LSb.AppendLine('</ul>');
    finally
      LAllIds.Free;
      LAllIds := nil;
    end;

    // Fog Map: nodes grouped by fog_state (the growing/shrinking map of foggy endpoints)
    LSb.AppendLine('<h2 id="fog-map">' + TAsWishRenderEvidence.T(ALocale, 'Fog Map', '雾区地图') + '</h2>');
    LSb.AppendLine('<p>Requirement endpoints still in the fog. Converges one-way: ' +
      '<code>unknown_unknowns</code> '#8594' <code>foggy</code> '#8594' ' +
      '<code>misty</code> '#8594' <code>clear</code>. ' +
      'Resolve each via an open exploration ticket.</p>');

    var LHasFog := False;
    for var LState in [AsWish.Models.fsUnknownUnknowns,
                       AsWish.Models.fsFoggy,
                       AsWish.Models.fsMisty] do
    begin
      var LStateStr := AsWish.Models.TSpecEnums.FogStateToStr(LState);
      var LFoundAny := False;
      LSb.AppendLine('<div class="fog-group">');
      LSb.AppendLine('<div class="fog-group-title"><span class="badge badge-fog-' +
        TAsWishRenderEvidence.FogStateCssClass(LState) + '">fog: ' + TAsWishRenderEvidence.HtmlEscape(LStateStr) + '</span></div>');

      EmitFogNodes(TAsWishRenderEvidence.T(ALocale, 'Function', '功能'), AFuncNodes, LState, LFoundAny, LHasFog);
      EmitFogNodes(TAsWishRenderEvidence.T(ALocale, 'Module', '模块'), AModuleNodes, LState, LFoundAny, LHasFog);
      EmitFogNodes(TAsWishRenderEvidence.T(ALocale, 'View', '界面'), AViewNodes, LState, LFoundAny, LHasFog);
      EmitFogNodes(TAsWishRenderEvidence.T(ALocale, 'Data', '数据'), ADataNodes, LState, LFoundAny, LHasFog);

      LSb.AppendLine('</div>');
    end;

    if not LHasFog then
      LSb.AppendLine('<p><em>No nodes in the fog. All requirement endpoints are clear.</em></p>');

    // Open Tickets: exploration tickets persisted in issues/doc-issues.yaml.
    // Only open tickets of the four exploration types are shown here.
    LSb.AppendLine('<h2 id="open-tickets">' + TAsWishRenderEvidence.T(ALocale, 'Open Tickets', '开放 Ticket') + '</h2>');
    var LTicketCount := 0;
    if AIssues <> nil then
    begin
      for var LI in AIssues do
      begin
        if LI.Status <> AsWish.Models.issOpen then Continue;
        if not (LI.IssueType in [AsWish.Models.itResearchTicket,
                                 AsWish.Models.itPrototypeTicket,
                                 AsWish.Models.itGrillingTicket,
                                 AsWish.Models.itFogUnknown]) then Continue;
        Inc(LTicketCount);
        var LTypeStr := AsWish.Models.TSpecEnums.IssueTypeToStr(LI.IssueType);
        var LSevStr := AsWish.Models.TSpecEnums.IssueSeverityToStr(LI.Severity);
        LSb.AppendLine('<div class="ticket">' +
          '<span class="badge">' + TAsWishRenderEvidence.HtmlEscape(LTypeStr) + '</span> ' +
          '<span class="badge">' + TAsWishRenderEvidence.HtmlEscape(LSevStr) + '</span> ' +
          TAsWishRenderEvidence.HtmlEscape(LI.Title) +
          ' <code>' + TAsWishRenderEvidence.HtmlEscape(LI.Id) + '</code>');
        if Length(LI.AffectedNodes) > 0 then
        begin
          LSb.Append(' <span class="ticket-meta">affects: ');
          for var J := 0 to High(LI.AffectedNodes) do
          begin
            if J > 0 then LSb.Append(', ');
            LSb.Append('<code>' + TAsWishRenderEvidence.HtmlEscape(LI.AffectedNodes[J]) + '</code>');
          end;
          LSb.AppendLine('</span>');
        end
        else
          LSb.AppendLine('');
        if LI.HasRequiresHuman then
        begin
          var LHumanity := 'AFK';
          if LI.RequiresHuman then LHumanity := 'HITL';
          LSb.AppendLine(' <span class="ticket-meta">' + LHumanity + '</span>');
        end;
        LSb.AppendLine('</div>');
      end;
    end;
    if LTicketCount = 0 then
      LSb.AppendLine('<p><em>No open exploration tickets. Open one from a fog node above.</em></p>');

    // JS Bridge: forward ticket-create button clicks to the WebView2 host.
    // Mirrors the tree-page handler. Ticket buttons are NOT greyed-out after a
    // click (a node may open multiple tickets), so the handler skips the
    // .posted swap for data-action="ticket-create".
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
    LSb.AppendLine('      // Ticket buttons stay re-clickable; only decision buttons grey out.');
    LSb.AppendLine('      if (action !== "ticket-create") {');
    LSb.AppendLine('        t.classList.add("posted");');
    LSb.AppendLine('        t.textContent = (action === "node-confirm" ? "'#$2713' posted" : "'#$2715' posted");');
    LSb.AppendLine('      }');
    LSb.AppendLine('    } else {');
    LSb.AppendLine('      alert("AsWish bridge unavailable. Open this page inside AsWish to create tickets.");');
    LSb.AppendLine('    }');
    LSb.AppendLine('  });');
    LSb.AppendLine('})();');
    LSb.AppendLine('</script>');

    LSb.Append(PageFooter);

    TAsWishStoreService.AtomicWriteTextFile(TPath.Combine(ABasePath, 'problems.html'),
      LSb.ToString);
  finally
    LSb.Free;
  end;
end;

class procedure TAsWishRenderEvidence.RenderBundlesPage(const ABasePath, ALocale: string; ABundles: TList<TSemanticBundle>; AFuncNodes, AModuleNodes, AViewNodes, ADataNodes: TList<TSpecNode>);
var
  LSb: TStringBuilder;
  LAllNodes: TDictionary<string, TSpecNode>;
begin
  LAllNodes := TDictionary<string, TSpecNode>.Create;
  LSb := TStringBuilder.Create;
  try
    // Build node lookup
    if AFuncNodes <> nil then for var N in AFuncNodes do LAllNodes.AddOrSetValue(N.Id, N);
    if AModuleNodes <> nil then for var N in AModuleNodes do LAllNodes.AddOrSetValue(N.Id, N);
    if AViewNodes <> nil then for var N in AViewNodes do LAllNodes.AddOrSetValue(N.Id, N);
    if ADataNodes <> nil then for var N in ADataNodes do LAllNodes.AddOrSetValue(N.Id, N);

    LSb.Append(TAsWishRenderEvidence.PageHeader(ALocale, TAsWishRenderEvidence.T(ALocale, 'Semantic Bundles', '语义束')));

    LSb.AppendLine('<style>');
    LSb.AppendLine('  .bundle { margin: 1em 0; padding: 0.8em; border: 1px solid #dee2e6; border-radius: 6px; }');
    LSb.AppendLine('  .bundle-title { font-size: 1.1em; font-weight: 600; margin-bottom: 0.3em; }');
    LSb.AppendLine('  .bundle-desc { color: #6c757d; font-size: 0.9em; margin-bottom: 0.5em; }');
    LSb.AppendLine('  .bundle-nodes { list-style: none; padding-left: 0; }');
    LSb.AppendLine('  .bundle-node { padding: 0.3em 0.5em; margin: 0.2em 0; border-radius: 3px; background: #f8f9fa; }');
    LSb.AppendLine('  .bundle-actions { margin-top: 0.5em; }');
    LSb.AppendLine('  .bundle-actions button { margin-right: 0.5em; padding: 0.3em 0.8em; cursor: pointer; }');
    LSb.AppendLine('  .btn-accept-all { background: #d4edda; border-color: #c3e6cb; color: #155724; }');
    LSb.AppendLine('  .btn-reject-all { background: #f8d7da; border-color: #f5c6cb; color: #721c24; }');
    LSb.AppendLine('</style>');

    LSb.AppendLine('<h1>Semantic Bundles</h1>');
    LSb.AppendLine('<p><a href="index.html">'#$2190' Back to index</a></p>');

    if (ABundles = nil) or (ABundles.Count = 0) then
      LSb.AppendLine('<p><em>' + TAsWishRenderEvidence.T(ALocale, 'No bundles defined. Bundles group related nodes for batch review.', '未定义语义束。语义束将相关节点分组供批量审阅。') + '</em></p>')
    else
    begin
      for var I := 0 to ABundles.Count - 1 do
      begin
        var LB := ABundles[I];
        LSb.AppendLine('<div class="bundle">');
        LSb.AppendLine('<div class="bundle-title">' + TAsWishRenderEvidence.HtmlEscape(LB.Title) + '</div>');
        if LB.Description <> '' then
          LSb.AppendLine('<div class="bundle-desc">' + TAsWishRenderEvidence.HtmlEscape(LB.Description) + '</div>');
        LSb.AppendLine('<ul class="bundle-nodes">');

        for var NId in LB.NodeIds do
        begin
          var LNode: TSpecNode;
          if LAllNodes.TryGetValue(NId, LNode) then
            LSb.AppendLine('<li class="bundle-node">' +
              TAsWishRenderEvidence.StatusBadge(AsWish.Models.TSpecEnums.NodeStatusToStr(LNode.Status)) + ' ' +
              TAsWishRenderEvidence.ConfidenceBadge(AsWish.Models.TSpecEnums.ConfidenceToStr(LNode.Confidence)) + ' ' +
              TAsWishRenderEvidence.HtmlEscape(LNode.Title) +
              ' <code>' + TAsWishRenderEvidence.HtmlEscape(NId) + '</code></li>')
          else
            LSb.AppendLine('<li class="bundle-node" style="color:#dc3545;">' +
              TAsWishRenderEvidence.HtmlEscape(NId) + ' (not found)</li>');
        end;

        LSb.AppendLine('</ul>');
        LSb.AppendLine('<div class="bundle-actions">');
        LSb.AppendLine('<button class="btn-accept-all" data-action="bundle-accept" data-bundle-id="' +
          TAsWishRenderEvidence.HtmlEscape(LB.Id) + '">' + TAsWishRenderEvidence.T(ALocale, 'Accept All', '全部接受') + '</button>');
        LSb.AppendLine('<button class="btn-reject-all" data-action="bundle-reject" data-bundle-id="' +
          TAsWishRenderEvidence.HtmlEscape(LB.Id) + '">' + TAsWishRenderEvidence.T(ALocale, 'Reject All', '全部拒绝') + '</button>');
        LSb.AppendLine('</div>');
        LSb.AppendLine('</div>');
      end;
    end;

    // JS Bridge for bundle actions
    LSb.AppendLine('<script>');
    LSb.AppendLine('(function() {');
    LSb.AppendLine('  var hasBridge = !!(window.chrome && window.chrome.webview && window.chrome.webview.postMessage);');
    LSb.AppendLine('  document.addEventListener("click", function(e) {');
    LSb.AppendLine('    var t = e.target;');
    LSb.AppendLine('    if (!(t instanceof HTMLElement)) return;');
    LSb.AppendLine('    var action = t.getAttribute("data-action");');
    LSb.AppendLine('    if (!action) return;');
    LSb.AppendLine('    var bundleId = t.getAttribute("data-bundle-id") || "";');
    LSb.AppendLine('    var msg = {');
    LSb.AppendLine('      action: action,');
    LSb.AppendLine('      bundle_id: bundleId');
    LSb.AppendLine('    };');
    LSb.AppendLine('    if (hasBridge) {');
    LSb.AppendLine('      try { window.chrome.webview.postMessage(JSON.stringify(msg)); }');
    LSb.AppendLine('      catch (err) { console.error("AsWish bridge:", err); return; }');
    LSb.AppendLine('      t.textContent = "posted"; t.disabled = true;');
    LSb.AppendLine('    } else {');
    LSb.AppendLine('      alert("AsWish bridge unavailable.");');
    LSb.AppendLine('    }');
    LSb.AppendLine('  });');
    LSb.AppendLine('})();');
    LSb.AppendLine('</script>');

    LSb.Append(PageFooter);

    TAsWishStoreService.AtomicWriteTextFile(TPath.Combine(ABasePath, 'bundles.html'),
      LSb.ToString);
  finally
    LSb.Free;
    LAllNodes.Free;
  end;
end;

class procedure TAsWishRenderEvidence.RenderNodeDetail(const ABasePath, ALocale: string; const ANode: TSpecNode);
var
  LSb: TStringBuilder;
begin
  LSb := TStringBuilder.Create;
  try
    LSb.Append(TAsWishRenderEvidence.PageHeader(ALocale, ANode.Title));
    LSb.AppendLine('<p><a href="index.html">'#$2190' ' +
      TAsWishRenderEvidence.T(ALocale, 'Back to index', '返回索引') + '</a></p>');
    LSb.AppendLine('<h1>' + TAsWishRenderEvidence.HtmlEscape(ANode.Title) + '</h1>');

    LSb.AppendLine('<div class="stat"><strong>' + TAsWishRenderEvidence.HtmlEscape(ANode.Id) +
      '</strong>' + TAsWishRenderEvidence.T(ALocale, 'Node ID', '节点 ID') + '</div>');
    LSb.AppendLine('<div class="stat"><strong>' + TAsWishRenderEvidence.HtmlEscape(
      AsWish.Models.TSpecEnums.NodeStatusToStr(ANode.Status)) +
      '</strong>' + TAsWishRenderEvidence.T(ALocale, 'Status', '状态') + '</div>');
    LSb.AppendLine('<div class="stat"><strong>' + TAsWishRenderEvidence.HtmlEscape(
      AsWish.Models.TSpecEnums.ConfidenceToStr(ANode.Confidence)) +
      '</strong>' + TAsWishRenderEvidence.T(ALocale, 'Confidence', '置信度') + '</div>');

    if ANode.Summary <> '' then
    begin
      LSb.AppendLine('<h2>' + TAsWishRenderEvidence.T(ALocale, 'Summary', '摘要') + '</h2>');
      LSb.AppendLine('<p>' + TAsWishRenderEvidence.HtmlEscape(ANode.Summary) + '</p>');
    end;

    if (ANode.GenStatus <> gsDraft) or (ANode.ReviewStatus <> rsUnreviewed) then
    begin
      LSb.AppendLine('<h2>' + TAsWishRenderEvidence.T(ALocale, 'Review state', '审阅状态') + '</h2>');
      LSb.AppendLine('<p><span class="badge">gen: ' + TAsWishRenderEvidence.HtmlEscape(
        AsWish.Models.TSpecEnums.GenStatusToStr(ANode.GenStatus)) +
        '</span><span class="badge">rev: ' + TAsWishRenderEvidence.HtmlEscape(
        AsWish.Models.TSpecEnums.ReviewStatusToStr(ANode.ReviewStatus)) +
        '</span></p>');
    end;

    if Length(ANode.SourceRefs) > 0 then
    begin
      LSb.AppendLine('<h2>' + TAsWishRenderEvidence.T(ALocale, 'Evidence', '证据') + '</h2>');
      LSb.AppendLine('<style>.trust-ref { background: #d1ecf1; color: #0c5460; ' +
        'text-decoration: none; padding: 0.1em 0.4em; border-radius: 3px; ' +
        'font-size: 0.9em; }</style>');
      LSb.AppendLine('<ul>');
      for var LR in ANode.SourceRefs do
        LSb.AppendLine('<li>' + TAsWishRenderEvidence.EvidenceRefHtml(ABasePath, LR.RefId, LR.Relevance) + '</li>');
      LSb.AppendLine('</ul>');
    end;

    if ANode.HasFogState then
    begin
      LSb.AppendLine('<h2>' + TAsWishRenderEvidence.T(ALocale, 'Fog state', '雾状态') + '</h2>');
      LSb.AppendLine('<p>' + TAsWishRenderEvidence.HtmlEscape(
        AsWish.Models.TSpecEnums.FogStateToStr(ANode.FogState)) + '</p>');
    end;

    // Natural Language intent input for this node (0-9 Standard Input)
    LSb.AppendLine('<h2>' + TAsWishRenderEvidence.T(ALocale, 'Natural Language Revision (I said)', '人类自然语言修订（我说）') + '</h2>');
    LSb.AppendLine('<div class="card card-i-said">');
    LSb.AppendLine('  <p>' + TAsWishRenderEvidence.T(ALocale, 'Express your revision intent for this node in plain natural language:', '使用自然语言提出你对该节点的修改意图：') + '</p>');
    LSb.AppendLine('  <textarea id="node-intent-input" class="form-textarea" placeholder="' +
      TAsWishRenderEvidence.T(ALocale, 'e.g., Update summary to support dark mode and keep existing settings compatible...',
        '例如：修改功能摘要，支持深色模式并保持现有配置兼容...') + '"></textarea>');
    LSb.AppendLine('  <div class="form-actions" style="margin-top: 0.8em;">');
    LSb.AppendLine('    <button class="btn-choice btn-choice-input" onclick="submitNodeIntent()">' +
      '<span class="choice-key">[9]</span> ' + TAsWishRenderEvidence.T(ALocale, 'Submit Intent for AI Interpretation', '提交意图并让 AI 生成理解') + '</button>');
    LSb.AppendLine('  </div>');
    LSb.AppendLine('</div>');

    LSb.AppendLine('<script>');
    LSb.AppendLine('  var hasBridge = !!(window.chrome && window.chrome.webview && window.chrome.webview.postMessage);');
    LSb.AppendLine('  function submitNodeIntent() {');
    LSb.AppendLine('    var txt = document.getElementById("node-intent-input").value.trim();');
    LSb.AppendLine('    if (!txt) { alert("Please enter your intent."); return; }');
    LSb.AppendLine('    if (hasBridge) {');
    LSb.AppendLine('      window.chrome.webview.postMessage(JSON.stringify({');
    LSb.AppendLine('        action: "changeset-submit",');
    LSb.AppendLine('        node_id: ' + TAsWishRenderEvidence.YamlEscape(ANode.Id) + ',');
    LSb.AppendLine('        tree: ' + TAsWishRenderEvidence.YamlEscape(TSpecEnums.TreeTypeToStr(ANode.Tree)) + ',');
    LSb.AppendLine('        intent_text: txt');
    LSb.AppendLine('      }));');
    LSb.AppendLine('    } else {');
    LSb.AppendLine('      alert("Action: changeset-submit for " + ' + TAsWishRenderEvidence.YamlEscape(ANode.Id) + ');');
    LSb.AppendLine('    }');
    LSb.AppendLine('  }');
    LSb.AppendLine('</script>');

    LSb.Append(PageFooter);
    TAsWishStoreService.AtomicWriteTextFile(TPath.Combine(ABasePath, 'node-detail.html'),
      LSb.ToString);
  finally
    LSb.Free;
  end;
end;

end.
