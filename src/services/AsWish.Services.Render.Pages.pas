{******************************************************************************
  AsWish.Services.Render.Pages
  WO-20261207-0110 P2: render page-group extraction.
******************************************************************************}
unit AsWish.Services.Render.Pages;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  AsWish.Models,
  AsWish.Services.Scan,
  AsWish.Services.SpecStore;

type
  TAsWishRenderPages = class
  private
    class function HtmlEscape(const S: string): string; static;
    class function T(const ALocale, AEn, AZh: string): string; static;
    class function YamlEscape(const S: string): string; static;
    class function PageHeader(const ALocale, ATitle: string): string; static;
    class function PageFooter: string; static;
    class function StatusBadge(const AStatus: string): string; static;
  public
    class procedure RenderChangeSetReviewPage(const ABasePath, ALocale: string; const AChangeSet: TChangeSet; ANodes: TList<TSpecNode>; const AProjectName: string; const ACommonsWarning: string);
    class procedure RenderVisualPreview(const ABasePath, ALocale: string; AViewNodes: TList<TSpecNode>; const AProjectName: string; const ARendererVersion: string);
    class procedure RenderScanReport(const ABasePath, ALocale: string; AScan: TAsWishScanService; const AProjectName, AProjectType: string);
    class procedure RenderIndex(const ABasePath, ALocale: string; const AProjectName: string; ATotalFiles: Integer; AFunc, AModule, AView, AData: TList<TSpecNode>; AIssues: TList<TSpecIssue>; AHasDataTree: Boolean);
  end;

implementation

uses
  System.Generics.Defaults,
  AsWish.Services.Render,
  System.IOUtils,
  System.DateUtils,
  System.StrUtils,
  Winapi.Windows;


class function TAsWishRenderPages.HtmlEscape(const S: string): string;
begin
  Result := S
    .Replace('&', '&amp;')
    .Replace('<', '&lt;')
    .Replace('>', '&gt;')
    .Replace('"', '&quot;');
end;

class function TAsWishRenderPages.T(const ALocale, AEn, AZh: string): string;
begin
  if ALocale = 'zh-CN' then
    Result := AZh
  else
    Result := AEn;
end;

class function TAsWishRenderPages.YamlEscape(const S: string): string;
begin
  Result := S.Replace('\', '\\').Replace('"', '\"').Replace(#13#10, '\n').Replace(#10, '\n');
end;

class function TAsWishRenderPages.PageHeader(const ALocale, ATitle: string): string;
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


class function TAsWishRenderPages.PageFooter: string;
begin
  Result :=
    '<footer>' + sLineBreak +
    '  Generated by AsWish at ' +
    HtmlEscape(FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)) + sLineBreak +
    '</footer>' + sLineBreak +
    '</body>' + sLineBreak +
    '</html>' + sLineBreak;
end;


class function TAsWishRenderPages.StatusBadge(const AStatus: string): string;
begin
  Result := '<span class="badge badge-' + AStatus + '">' +
    TAsWishRenderPages.HtmlEscape(AStatus) + '</span>';
end;



class procedure TAsWishRenderPages.RenderChangeSetReviewPage(const ABasePath, ALocale: string; const AChangeSet: TChangeSet; ANodes: TList<TSpecNode>; const AProjectName: string; const ACommonsWarning: string);
var
  LSb: TStringBuilder;
  LTargetTitle: string;
  I: Integer;
  LItem: TChangeItem;
  LSourceText, LSourceBadgeClass: string;
  LTreeName: string;
begin
  LTargetTitle := AChangeSet.IntentNodeId;
  if ANodes <> nil then
    for var LN in ANodes do
      if LN.Id = AChangeSet.IntentNodeId then
      begin
        LTargetTitle := LN.Title + ' (' + LN.Id + ')';
        Break;
      end;

  LSb := TStringBuilder.Create;
  try
    LSb.Append(TAsWishRenderPages.PageHeader(ALocale, TAsWishRenderPages.T(ALocale, 'Review AI Interpretation', '审阅 AI 理解与提议')));

    // Top navigation
    LSb.AppendLine('<div style="margin-bottom: 1.5em; display: flex; justify-content: space-between; align-items: center;">');
    LSb.AppendLine('  <a href="index.html">&#8592; ' + TAsWishRenderPages.T(ALocale, 'Back to Project Dashboard', '返回项目概览') + '</a>');
    LSb.AppendLine('  <span class="badge badge-doc">' + TAsWishRenderPages.T(ALocale, 'ChangeSet ID: ', '变更集编号：') + TAsWishRenderPages.HtmlEscape(AChangeSet.Id) + '</span>');
    LSb.AppendLine('</div>');

    if ACommonsWarning <> '' then
    begin
      LSb.AppendLine('<div class="card card-commons-warning" style="background: #fffbeb; border: 1px solid #f59e0b; color: #92400e; padding: 12px; margin-bottom: 1.5em; border-radius: 6px;">');
      LSb.AppendLine('  <strong>&#9888; ' + TAsWishRenderPages.HtmlEscape(ACommonsWarning) + '</strong>');
      LSb.AppendLine('</div>');
    end;

    LSb.AppendLine('<h1>' + TAsWishRenderPages.T(ALocale, 'AI Understanding & Proposed Changes', 'AI 理解与变更提议') + '</h1>');
    LSb.AppendLine('<p style="color: #64748b; margin-top: -0.5em;">' +
      TAsWishRenderPages.T(ALocale, 'Review the 4-layer information model below. Only your explicit Decision can modify the Canonical Spec.',
        '请审阅下方四层信息模型。只有你的明确裁决才能写入正式规范。') + '</p>');

    // -------------------------------------------------------------
    // ① I said (我说)
    // -------------------------------------------------------------
    LSb.AppendLine('<div class="card card-i-said">');
    LSb.AppendLine('  <h2>' + TAsWishRenderPages.T(ALocale, '1. I said (Your Original Intent)', '1. 我说（你的原始意图）') + '</h2>');
    LSb.AppendLine('  <div class="intent-box">');
    LSb.AppendLine('    <p class="intent-text">&ldquo;' + TAsWishRenderPages.HtmlEscape(AChangeSet.RawUserIntent) + '&rdquo;</p>');
    LSb.AppendLine('    <div class="intent-meta">');
    LSb.AppendLine('      <span><strong>' + TAsWishRenderPages.T(ALocale, 'Target Node: ', '目标节点：') + '</strong><code>' + TAsWishRenderPages.HtmlEscape(LTargetTitle) + '</code></span>');
    LSb.AppendLine('      <span><strong>' + TAsWishRenderPages.T(ALocale, 'Author: ', '提出方：') + '</strong>' + TAsWishRenderPages.HtmlEscape(AChangeSet.Author) + '</span>');
    if AChangeSet.CreatedAt <> 0 then
      LSb.AppendLine('      <span><strong>' + TAsWishRenderPages.T(ALocale, 'Time: ', '时间：') + '</strong>' + TAsWishRenderPages.HtmlEscape(FormatDateTime('yyyy-mm-dd hh:nn:ss', AChangeSet.CreatedAt)) + '</span>');
    LSb.AppendLine('    </div>');
    LSb.AppendLine('  </div>');
    LSb.AppendLine('</div>');

    // -------------------------------------------------------------
    // ② AI understood (AI 理解)
    // -------------------------------------------------------------
    LSb.AppendLine('<div class="card card-ai-understood">');
    LSb.AppendLine('  <h2>' + TAsWishRenderPages.T(ALocale, '2. AI understood (AI Interpretation)', '2. AI 理解（意图解析与提议）') + '</h2>');
    LSb.AppendLine('  <p>' + TAsWishRenderPages.T(ALocale, 'Based on your intent, the AI interpreted the following structural changes. This is a proposal and has <strong>NOT</strong> modified the Canonical Spec.',
      '根据你的意图，AI 提议了以下具体变更。这是待审阅的理解提议，<strong>尚未</strong>写入正式规范。') + '</p>');
    LSb.AppendLine('</div>');

    // -------------------------------------------------------------
    // ③ Changes (准备改变什么)
    // -------------------------------------------------------------
    LSb.AppendLine('<div class="card card-changes">');
    LSb.AppendLine('  <h2>' + TAsWishRenderPages.T(ALocale, '3. Changes & Affected Projections', '3. 准备改变什么（变更明细与受影响范围）') + '</h2>');

    // Changes table
    LSb.AppendLine('  <table class="changes-table">');
    LSb.AppendLine('    <thead><tr>');
    LSb.AppendLine('      <th>#</th>');
    LSb.AppendLine('      <th>' + TAsWishRenderPages.T(ALocale, 'Target / Tree', '目标 / 投影') + '</th>');
    LSb.AppendLine('      <th>' + TAsWishRenderPages.T(ALocale, 'Field', '变更字段') + '</th>');
    LSb.AppendLine('      <th>' + TAsWishRenderPages.T(ALocale, 'Before (Current)', '变更前 (当前)') + '</th>');
    LSb.AppendLine('      <th>' + TAsWishRenderPages.T(ALocale, 'After (Proposed)', '变更后 (提议)') + '</th>');
    LSb.AppendLine('      <th>' + TAsWishRenderPages.T(ALocale, 'Source', '来源性质') + '</th>');
    LSb.AppendLine('      <th>' + TAsWishRenderPages.T(ALocale, 'Reason', '提议理由') + '</th>');
    LSb.AppendLine('    </tr></thead>');
    LSb.AppendLine('    <tbody>');

    if Length(AChangeSet.Items) = 0 then
    begin
      LSb.AppendLine('    <tr><td colspan="7"><em>' + TAsWishRenderPages.T(ALocale, 'No change items in this ChangeSet.', '此变更集无具体变更项。') + '</em></td></tr>');
    end
    else
    begin
      for I := 0 to Length(AChangeSet.Items) - 1 do
      begin
        LItem := AChangeSet.Items[I];
        case LItem.TargetTree of
          ttFunction: LTreeName := TAsWishRenderPages.T(ALocale, 'Function Tree', '功能树');
          ttModule:   LTreeName := TAsWishRenderPages.T(ALocale, 'Module Tree', '模块树');
          ttView:     LTreeName := TAsWishRenderPages.T(ALocale, 'View Tree', '视图树');
          ttData:     LTreeName := TAsWishRenderPages.T(ALocale, 'Data Tree', '数据树');
        else
          LTreeName := 'Tree';
        end;

        case LItem.SourceType of
          cstExplicit:
          begin
            LSourceText := TAsWishRenderPages.T(ALocale, 'Explicitly Requested', '你明确提出');
            LSourceBadgeClass := 'badge-source-explicit';
          end;
          cstInferred:
          begin
            LSourceText := TAsWishRenderPages.T(ALocale, 'AI Inferred', 'AI 推断');
            LSourceBadgeClass := 'badge-source-inferred';
          end;
        else
          LSourceText := TAsWishRenderPages.T(ALocale, 'Uncertain / Unknown', '尚未确定');
          LSourceBadgeClass := 'badge-source-unknown';
        end;

        LSb.AppendLine('    <tr>');
        LSb.AppendLine('      <td><strong>' + IntToStr(I + 1) + '</strong></td>');
        LSb.AppendLine('      <td><code>' + TAsWishRenderPages.HtmlEscape(LItem.TargetNodeId) + '</code><br><small style="color:#64748b;">' + TAsWishRenderPages.HtmlEscape(LTreeName) + '</small></td>');
        LSb.AppendLine('      <td><code>' + TAsWishRenderPages.HtmlEscape(LItem.Field) + '</code></td>');
        LSb.AppendLine('      <td><div class="diff-before">' + TAsWishRenderPages.HtmlEscape(LItem.BeforeValue) + '</div></td>');
        LSb.AppendLine('      <td><div class="diff-after">' + TAsWishRenderPages.HtmlEscape(LItem.AfterValue) + '</div></td>');
        LSb.AppendLine('      <td><span class="badge ' + LSourceBadgeClass + '">' + TAsWishRenderPages.HtmlEscape(LSourceText) + '</span></td>');
        LSb.AppendLine('      <td>' + TAsWishRenderPages.HtmlEscape(LItem.Reason) + '</td>');
        LSb.AppendLine('    </tr>');
      end;
    end;
    LSb.AppendLine('    </tbody>');
    LSb.AppendLine('  </table>');

    // Affected Projections
    if Length(AChangeSet.AffectedProjections) > 0 then
    begin
      LSb.AppendLine('  <div style="margin-top: 1em;">');
      LSb.AppendLine('    <strong>' + TAsWishRenderPages.T(ALocale, 'Affected Projections (via Semantic Bundles): ', '受影响投影（根据语义束计算）：') + '</strong>');
      for var LP in AChangeSet.AffectedProjections do
      begin
        case LP of
          ttFunction: LSb.AppendLine('<span class="badge badge-doc">Function</span>');
          ttModule:   LSb.AppendLine('<span class="badge badge-code">Module</span>');
          ttView:     LSb.AppendLine('<span class="badge badge-ui">View</span>');
          ttData:     LSb.AppendLine('<span class="badge badge-config">Data</span>');
        end;
      end;
      LSb.AppendLine('  </div>');
    end;
    LSb.AppendLine('</div>');

    // -------------------------------------------------------------
    // ④ Decision & 0–9 Action Surface (你是否同意这个理解)
    // -------------------------------------------------------------
    LSb.AppendLine('<div class="card card-decision">');
    LSb.AppendLine('  <h2>' + TAsWishRenderPages.T(ALocale, '4. Decision (0–9 Universal Choice)', '4. 你的裁决（0–9 统一选择交互）') + '</h2>');
    LSb.AppendLine('  <p>' + TAsWishRenderPages.T(ALocale, 'Choose your decision below using mouse or press number keys (1–4, 8, 9, 0):', '使用鼠标点击或按键盘数字键 (1–4, 8, 9, 0) 作出裁决：') + '</p>');

    LSb.AppendLine('  <div class="choice-container">');

    // 1: Accept
    LSb.AppendLine('    <button id="btn-1" class="btn-choice btn-choice-opt btn-choice-rec" onclick="doAccept()">');
    LSb.AppendLine('      <span class="choice-key">[1]</span> ' + TAsWishRenderPages.T(ALocale, 'Accept this interpretation and apply to Canonical Spec', '接受这个理解并写入规范 (Accept)') + ' <span class="rec-badge">' + TAsWishRenderPages.T(ALocale, 'Recommended', '推荐') + '</span>');
    LSb.AppendLine('    </button>');

    // 2: Itemized review
    LSb.AppendLine('    <button id="btn-2" class="btn-choice btn-choice-opt" onclick="toggleItemized()">');
    LSb.AppendLine('      <span class="choice-key">[2]</span> ' + TAsWishRenderPages.T(ALocale, 'Itemized review (Confirm each change item individually)', '逐项分项确认 (Itemized Review)') + '');
    LSb.AppendLine('    </button>');

    // 3: Clarify
    LSb.AppendLine('    <button id="btn-3" class="btn-choice btn-choice-opt" onclick="toggleClarifyForm()">');
    LSb.AppendLine('      <span class="choice-key">[3]</span> ' + TAsWishRenderPages.T(ALocale, 'Refine detail / Request clarification before accept (Clarify)', '修改细节 / 补充说明后接受 (Clarify)') + '');
    LSb.AppendLine('    </button>');

    // 4: Reject
    LSb.AppendLine('    <button id="btn-4" class="btn-choice btn-choice-opt btn-choice-danger" onclick="doReject()">');
    LSb.AppendLine('      <span class="choice-key">[4]</span> ' + TAsWishRenderPages.T(ALocale, 'Reject this interpretation (Canonical Spec remains untouched)', '拒绝这个理解 (Reject，规范保持不变)') + '');
    LSb.AppendLine('    </button>');

    // Divider
    LSb.AppendLine('    <div class="choice-divider"></div>');

    // 8: Regenerate
    LSb.AppendLine('    <button id="btn-8" class="btn-choice btn-choice-regen" onclick="doRegenerate()">');
    LSb.AppendLine('      <span class="choice-key">[8]</span> ' + TAsWishRenderPages.T(ALocale, 'Regenerate interpretation (AI re-interprets intent, not a Decision)', '让 AI 重新生成理解 (Regenerate，非决策)') + '');
    LSb.AppendLine('    </button>');

    // 9: Human override
    LSb.AppendLine('    <button id="btn-9" class="btn-choice btn-choice-input" onclick="toggleEscapeHatch()">');
    LSb.AppendLine('      <span class="choice-key">[9]</span> ' + TAsWishRenderPages.T(ALocale, 'Describe myself / New natural language (Escape Hatch)', '我自己说明 / 输入新意图 (Escape Hatch)') + '');
    LSb.AppendLine('    </button>');

    // 0: Back
    LSb.AppendLine('    <button id="btn-0" class="btn-choice btn-choice-back" onclick="doBack()">');
    LSb.AppendLine('      <span class="choice-key">[0]</span> ' + TAsWishRenderPages.T(ALocale, 'Back to Dashboard (Navigation only, does NOT reject)', '返回上一步 (Back，纯导航不裁决)') + '');
    LSb.AppendLine('    </button>');

    LSb.AppendLine('  </div>');

    // Clarify inline form
    LSb.AppendLine('  <div id="clarify-panel" class="form-panel" style="display:none;">');
    LSb.AppendLine('    <h3>' + TAsWishRenderPages.T(ALocale, 'Clarification & Detail Refinement', '补充细节与澄清说明') + '</h3>');
    LSb.AppendLine('    <p style="color:#64748b;">' + TAsWishRenderPages.T(ALocale, 'Describe what specific adjustment you want AI to take into account:', '请填写你想调整或补充的具体细节：') + '</p>');
    LSb.AppendLine('    <textarea id="clarify-input" class="form-textarea" placeholder="' + TAsWishRenderPages.T(ALocale, 'e.g., Only enable dark mode for main dashboard, keep sidebar theme unchanged...', '例如：仅对主仪表盘启用深色模式，侧边栏保持不变...') + '"></textarea>');
    LSb.AppendLine('    <div class="form-actions">');
    LSb.AppendLine('      <button class="btn-primary" onclick="submitClarify()">' + TAsWishRenderPages.T(ALocale, 'Submit Clarification', '提交澄清') + '</button>');
    LSb.AppendLine('      <button class="btn-secondary" onclick="toggleClarifyForm()">' + TAsWishRenderPages.T(ALocale, 'Cancel', '取消') + '</button>');
    LSb.AppendLine('    </div>');
    LSb.AppendLine('  </div>');

    // Escape hatch inline form
    LSb.AppendLine('  <div id="escape-panel" class="form-panel" style="display:none;">');
    LSb.AppendLine('    <h3>' + TAsWishRenderPages.T(ALocale, 'New Intent (Human Override)', '输入新意图（人类自主表达）') + '</h3>');
    LSb.AppendLine('    <textarea id="new-intent-input" class="form-textarea" placeholder="' + TAsWishRenderPages.T(ALocale, 'Type your revision intent in natural language...', '使用自然语言输入新的意图...') + '"></textarea>');
    LSb.AppendLine('    <div class="form-actions">');
    LSb.AppendLine('      <button class="btn-primary" onclick="submitNewIntent()">' + TAsWishRenderPages.T(ALocale, 'Submit New Intent', '提交新意图') + '</button>');
    LSb.AppendLine('      <button class="btn-secondary" onclick="toggleEscapeHatch()">' + TAsWishRenderPages.T(ALocale, 'Cancel', '取消') + '</button>');
    LSb.AppendLine('    </div>');
    LSb.AppendLine('  </div>');

    // Status banner
    LSb.AppendLine('  <div id="status-banner" class="status-banner" style="display:none;"></div>');
    LSb.AppendLine('</div>');

    // Embedded JavaScript
    LSb.AppendLine('<script>');
    LSb.AppendLine('  var changeSetId = ' + TAsWishRenderPages.YamlEscape(AChangeSet.Id) + ';');
    LSb.AppendLine('  var targetNodeId = ' + TAsWishRenderPages.YamlEscape(AChangeSet.IntentNodeId) + ';');
    LSb.AppendLine('  var rawIntent = ' + TAsWishRenderPages.YamlEscape(AChangeSet.RawUserIntent) + ';');
    LSb.AppendLine('  var hasBridge = !!(window.chrome && window.chrome.webview && window.chrome.webview.postMessage);');
    LSb.AppendLine('');
    LSb.AppendLine('  function post(msg) {');
    LSb.AppendLine('    if (hasBridge) {');
    LSb.AppendLine('      try { window.chrome.webview.postMessage(JSON.stringify(msg)); }');
    LSb.AppendLine('      catch (e) { console.error(e); }');
    LSb.AppendLine('    } else {');
    LSb.AppendLine('      alert("Action: " + msg.action + " (WebView2 bridge offline)");');
    LSb.AppendLine('    }');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function doAccept() {');
    LSb.AppendLine('    post({ action: "changeset-accept", changeset_id: changeSetId, rationale: "Accepted via Review UI" });');
    LSb.AppendLine('    showBanner("Accept decision recorded. Applying to Canonical Spec...", "success");');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function doReject() {');
    LSb.AppendLine('    post({ action: "changeset-reject", changeset_id: changeSetId, rationale: "Rejected via Review UI" });');
    LSb.AppendLine('    showBanner("Reject decision recorded. Canonical Spec remains untouched.", "danger");');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function toggleClarifyForm() {');
    LSb.AppendLine('    var p = document.getElementById("clarify-panel");');
    LSb.AppendLine('    p.style.display = (p.style.display === "none") ? "block" : "none";');
    LSb.AppendLine('    if (p.style.display === "block") { document.getElementById("clarify-input").focus(); }');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function submitClarify() {');
    LSb.AppendLine('    var val = document.getElementById("clarify-input").value.trim();');
    LSb.AppendLine('    if (!val) { alert("Please enter clarification text."); return; }');
    LSb.AppendLine('    post({ action: "changeset-clarify", changeset_id: changeSetId, clarification: val });');
    LSb.AppendLine('    showBanner("Clarification recorded. Canonical Spec remains untouched.", "info");');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function doRegenerate() {');
    LSb.AppendLine('    post({ action: "changeset-regenerate", node_id: targetNodeId, tree: ' + TAsWishRenderPages.YamlEscape(TSpecEnums.TreeTypeToStr(AChangeSet.IntentTree)) + ', intent_text: rawIntent });');
    LSb.AppendLine('    showBanner("Re-generating interpretation with AI...", "info");');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function toggleEscapeHatch() {');
    LSb.AppendLine('    var p = document.getElementById("escape-panel");');
    LSb.AppendLine('    p.style.display = (p.style.display === "none") ? "block" : "none";');
    LSb.AppendLine('    if (p.style.display === "block") { document.getElementById("new-intent-input").focus(); }');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function submitNewIntent() {');
    LSb.AppendLine('    var val = document.getElementById("new-intent-input").value.trim();');
    LSb.AppendLine('    if (!val) { alert("Please enter your intent."); return; }');
    LSb.AppendLine('    post({ action: "changeset-submit", node_id: targetNodeId, tree: ' + TAsWishRenderPages.YamlEscape(TSpecEnums.TreeTypeToStr(AChangeSet.IntentTree)) + ', intent_text: val });');
    LSb.AppendLine('    showBanner("Submitted new intent. Interpreting...", "info");');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function doBack() {');
    LSb.AppendLine('    window.location.href = "index.html";');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function toggleItemized() {');
    LSb.AppendLine('    alert("All change items are displayed in the table above with Before/After details.");');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  function showBanner(text, type) {');
    LSb.AppendLine('    var b = document.getElementById("status-banner");');
    LSb.AppendLine('    b.className = "status-banner status-" + type;');
    LSb.AppendLine('    b.innerHTML = text;');
    LSb.AppendLine('    b.style.display = "block";');
    LSb.AppendLine('  }');
    LSb.AppendLine('');
    LSb.AppendLine('  // Keyboard shortcuts for 0..9 standard');
    LSb.AppendLine('  document.addEventListener("keydown", function(e) {');
    LSb.AppendLine('    var tag = (e.target && e.target.tagName) ? e.target.tagName.toUpperCase() : "";');
    LSb.AppendLine('    if (tag === "INPUT" || tag === "TEXTAREA") return;');
    LSb.AppendLine('    switch(e.key) {');
    LSb.AppendLine('      case "1": doAccept(); break;');
    LSb.AppendLine('      case "2": toggleItemized(); break;');
    LSb.AppendLine('      case "3": toggleClarifyForm(); break;');
    LSb.AppendLine('      case "4": doReject(); break;');
    LSb.AppendLine('      case "8": doRegenerate(); break;');
    LSb.AppendLine('      case "9": toggleEscapeHatch(); break;');
    LSb.AppendLine('      case "0": doBack(); break;');
    LSb.AppendLine('    }');
    LSb.AppendLine('  });');
    LSb.AppendLine('</script>');

    LSb.Append(PageFooter);

    TAsWishStoreService.AtomicWriteTextFile(TPath.Combine(ABasePath, 'changeset-review.html'),
      LSb.ToString);
  finally
    LSb.Free;
  end;
end;

class procedure TAsWishRenderPages.RenderVisualPreview(const ABasePath, ALocale: string; AViewNodes: TList<TSpecNode>; const AProjectName: string; const ARendererVersion: string);
var
  LSb: TStringBuilder;
  LVersion: string;

  procedure RenderNodeWireframe(const ANode: TSpecNode; ALevel: Integer);
  var
    LChildren: TList<TSpecNode>;
    LKindLower: string;
    LBoxClass: string;
  begin
    LKindLower := LowerCase(ANode.Kind);
    if (LKindLower = 'page') or (LKindLower = 'form') or (LKindLower = 'window') then
      LBoxClass := 'wf-page'
    else if (LKindLower = 'section') or (LKindLower = 'container') or (LKindLower = 'panel') or (LKindLower = 'group') then
      LBoxClass := 'wf-section'
    else
      LBoxClass := 'wf-component';

    LSb.AppendLine('<div class="wf-box ' + LBoxClass + '">');
    LSb.AppendLine('  <div class="wf-header">');
    LSb.AppendLine('    <span class="wf-kind-badge">' + TAsWishRenderPages.HtmlEscape(ANode.Kind) + '</span>');
    LSb.AppendLine('    <strong class="wf-title">' + TAsWishRenderPages.HtmlEscape(ANode.Title) + '</strong>');
    LSb.AppendLine('    <code class="wf-id">' + TAsWishRenderPages.HtmlEscape(ANode.Id) + '</code>');
    LSb.AppendLine('    <span class="badge">' + TAsWishRenderPages.HtmlEscape(TSpecEnums.ConfidenceToStr(ANode.Confidence)) + '</span>');
    LSb.AppendLine('  </div>');

    if ANode.Summary <> '' then
      LSb.AppendLine('  <div class="wf-summary">' + TAsWishRenderPages.HtmlEscape(ANode.Summary) + '</div>');

    // Find and render children
    LChildren := TList<TSpecNode>.Create;
    try
      if AViewNodes <> nil then
        for var LN in AViewNodes do
          if LN.ParentId = ANode.Id then
            LChildren.Add(LN);

      if LChildren.Count > 0 then
      begin
        LSb.AppendLine('  <div class="wf-children">');
        for var LChild in LChildren do
          RenderNodeWireframe(LChild, ALevel + 1);
        LSb.AppendLine('  </div>');
      end;
    finally
      LChildren.Free;
    end;

    LSb.AppendLine('</div>');
  end;

var
  LRoots: TList<TSpecNode>;
begin
  LVersion := ARendererVersion;
  if LVersion = '' then LVersion := 'wireframe-v1.0';

  LSb := TStringBuilder.Create;
  try
    LSb.Append(TAsWishRenderPages.PageHeader(ALocale, TAsWishRenderPages.T(ALocale, 'Visual Spec Preview (Wireframe)', '视觉规格基线预览（结构线框）')));

    // Top Navigation & Renderer Meta
    LSb.AppendLine('<div style="margin-bottom: 1.5em; display: flex; justify-content: space-between; align-items: center;">');
    LSb.AppendLine('  <a href="index.html">&#8592; ' + TAsWishRenderPages.T(ALocale, 'Back to Project Dashboard', '返回项目概览') + '</a>');
    LSb.AppendLine('  <div>');
    LSb.AppendLine('    <span class="badge badge-ui">' + TAsWishRenderPages.T(ALocale, 'Renderer: ', '渲染引擎：') + TAsWishRenderPages.HtmlEscape(LVersion) + '</span>');
    LSb.AppendLine('    <span class="badge badge-doc">' + TAsWishRenderPages.T(ALocale, 'View Spec Representation', '视图规格表现层') + '</span>');
    LSb.AppendLine('  </div>');
    LSb.AppendLine('</div>');

    LSb.AppendLine('<h1>' + TAsWishRenderPages.T(ALocale, 'Visual Specification Preview (Wireframe Baseline)', '视觉规格基线预览（结构线框）') + '</h1>');
    LSb.AppendLine('<p style="color: #64748b; margin-top: -0.5em;">' +
      TAsWishRenderPages.T(ALocale, 'Deterministic structural representation of View Spec (Page &rarr; Section &rarr; Component &rarr; Hierarchy).',
        '根据 View Spec 确定性生成的结构线框（页面 &rarr; 区域 &rarr; 组件 &rarr; 层级结构）。') + '</p>');

    // Visual Preview Canvas / Blueprint Container
    LSb.AppendLine('<div class="card card-changes" style="background: #fafbfc; border: 1px solid #cbd5e1; padding: 1.5em;">');

    if (AViewNodes = nil) or (AViewNodes.Count = 0) then
    begin
      LSb.AppendLine('  <div style="text-align: center; padding: 3em; color: #94a3b8;">');
      LSb.AppendLine('    <p style="font-size: 1.2em;">' + TAsWishRenderPages.T(ALocale, 'No View Spec nodes available.', '当前视图规格树为空。') + '</p>');
      LSb.AppendLine('    <p>' + TAsWishRenderPages.T(ALocale, 'Run project scan or ingest View nodes to preview wireframes.', '运行项目扫描或录入视图节点以生成结构线框。') + '</p>');
      LSb.AppendLine('  </div>');
    end
    else
    begin
      // Identify root nodes (nodes whose parent_id is empty or not in view node list)
      LRoots := TList<TSpecNode>.Create;
      try
        for var LNode in AViewNodes do
        begin
          var LHasParentInTree := False;
          if LNode.ParentId <> '' then
            for var LOther in AViewNodes do
              if LOther.Id = LNode.ParentId then
              begin
                LHasParentInTree := True;
                Break;
              end;

          if not LHasParentInTree then
            LRoots.Add(LNode);
        end;

        LSb.AppendLine('  <div class="wireframe-canvas">');
        for var LRoot in LRoots do
          RenderNodeWireframe(LRoot, 0);
        LSb.AppendLine('  </div>');
      finally
        LRoots.Free;
      end;
    end;

    LSb.AppendLine('</div>');

    // 0-9 Universal Choice Actions
    LSb.AppendLine('<div class="card card-decision" style="margin-top: 1.5em;">');
    LSb.AppendLine('  <h2>' + TAsWishRenderPages.T(ALocale, 'Visual Baseline Actions', '视觉规格基线操作') + '</h2>');
    LSb.AppendLine('  <p>' + TAsWishRenderPages.T(ALocale, 'Confirm this View Spec representation as an Accepted Visual Baseline, or propose revisions:',
      '将此视图表现确认为正式视觉规格基线（Accepted Visual Baseline），或提出自然语言修订：') + '</p>');

    LSb.AppendLine('  <div class="choice-container">');
    LSb.AppendLine('    <button id="btn-1" class="btn-choice btn-choice-opt btn-choice-rec" onclick="doConfirmVisualBaseline()">');
    LSb.AppendLine('      <span class="choice-key">[1]</span> ' + TAsWishRenderPages.T(ALocale, 'Confirm as Accepted Visual Baseline', '确认为正式视觉规格基线 (Confirm)') + ' <span class="rec-badge">' + TAsWishRenderPages.T(ALocale, 'Recommended', '推荐') + '</span>');
    LSb.AppendLine('    </button>');

    LSb.AppendLine('    <button id="btn-9" class="btn-choice btn-choice-input" onclick="toggleRevisionForm()">');
    LSb.AppendLine('      <span class="choice-key">[9]</span> ' + TAsWishRenderPages.T(ALocale, 'Propose Visual Revision in Natural Language', '提出自然语言修改意图 (Propose Revision)') + '');
    LSb.AppendLine('    </button>');

    LSb.AppendLine('    <button id="btn-0" class="btn-choice btn-choice-back" onclick="doBack()">');
    LSb.AppendLine('      <span class="choice-key">[0]</span> ' + TAsWishRenderPages.T(ALocale, 'Back to Dashboard', '返回上一步 (Back)') + '');
    LSb.AppendLine('    </button>');
    LSb.AppendLine('  </div>');

    // Revision inline form
    LSb.AppendLine('  <div id="revision-panel" class="form-panel" style="display:none;">');
    LSb.AppendLine('    <h3>' + TAsWishRenderPages.T(ALocale, 'Propose Visual Revision', '提出视图修改意向') + '</h3>');
    LSb.AppendLine('    <textarea id="visual-revision-input" class="form-textarea" placeholder="' +
      TAsWishRenderPages.T(ALocale, 'e.g., Move back button to bottom panel, add search bar in header...', '例如：将返回按钮移到底部面板，在顶部导航栏增加搜索框...') + '"></textarea>');
    LSb.AppendLine('    <div class="form-actions">');
    LSb.AppendLine('      <button class="btn-primary" onclick="submitVisualRevision()">' + TAsWishRenderPages.T(ALocale, 'Submit Revision Intent', '提交修改意图') + '</button>');
    LSb.AppendLine('      <button class="btn-secondary" onclick="toggleRevisionForm()">' + TAsWishRenderPages.T(ALocale, 'Cancel', '取消') + '</button>');
    LSb.AppendLine('    </div>');
    LSb.AppendLine('  </div>');

    LSb.AppendLine('  <div id="status-banner" class="status-banner" style="display:none;"></div>');
    LSb.AppendLine('</div>');

    // JavaScript Bridge & Keyboard Shortcuts
    LSb.AppendLine('<script>');
    LSb.AppendLine('  var hasBridge = !!(window.chrome && window.chrome.webview && window.chrome.webview.postMessage);');
    LSb.AppendLine('  function post(msg) {');
    LSb.AppendLine('    if (hasBridge) {');
    LSb.AppendLine('      try { window.chrome.webview.postMessage(JSON.stringify(msg)); }');
    LSb.AppendLine('      catch (e) { console.error(e); }');
    LSb.AppendLine('    } else {');
    LSb.AppendLine('      alert("Action: " + msg.action + " (WebView2 bridge offline)");');
    LSb.AppendLine('    }');
    LSb.AppendLine('  }');
    LSb.AppendLine('  function doConfirmVisualBaseline() {');
    LSb.AppendLine('    post({ action: "visual-confirm", rationale: "Confirmed via Visual Preview UI" });');
    LSb.AppendLine('    showBanner("Visual baseline confirmed and frozen.", "success");');
    LSb.AppendLine('  }');
    LSb.AppendLine('  function toggleRevisionForm() {');
    LSb.AppendLine('    var p = document.getElementById("revision-panel");');
    LSb.AppendLine('    p.style.display = (p.style.display === "none") ? "block" : "none";');
    LSb.AppendLine('    if (p.style.display === "block") { document.getElementById("visual-revision-input").focus(); }');
    LSb.AppendLine('  }');
    LSb.AppendLine('  function submitVisualRevision() {');
    LSb.AppendLine('    var val = document.getElementById("visual-revision-input").value.trim();');
    LSb.AppendLine('    if (!val) { alert("Please enter revision intent."); return; }');
    LSb.AppendLine('    post({ action: "changeset-submit", node_id: "root-view", intent_text: val });');
    LSb.AppendLine('    showBanner("Submitted visual revision intent. Interpreting...", "info");');
    LSb.AppendLine('  }');
    LSb.AppendLine('  function doBack() { window.location.href = "index.html"; }');
    LSb.AppendLine('  function showBanner(text, type) {');
    LSb.AppendLine('    var b = document.getElementById("status-banner");');
    LSb.AppendLine('    b.className = "status-banner status-" + type;');
    LSb.AppendLine('    b.innerHTML = text;');
    LSb.AppendLine('    b.style.display = "block";');
    LSb.AppendLine('  }');
    LSb.AppendLine('  document.addEventListener("keydown", function(e) {');
    LSb.AppendLine('    var tag = (e.target && e.target.tagName) ? e.target.tagName.toUpperCase() : "";');
    LSb.AppendLine('    if (tag === "INPUT" || tag === "TEXTAREA") return;');
    LSb.AppendLine('    if (e.key === "1") doConfirmVisualBaseline();');
    LSb.AppendLine('    else if (e.key === "9") toggleRevisionForm();');
    LSb.AppendLine('    else if (e.key === "0") doBack();');
    LSb.AppendLine('  });');
    LSb.AppendLine('</script>');

    LSb.Append(PageFooter);

    TAsWishStoreService.AtomicWriteTextFile(TPath.Combine(ABasePath, 'visual-preview.html'),
      LSb.ToString);
  finally
    LSb.Free;
  end;
end;

class procedure TAsWishRenderPages.RenderScanReport(const ABasePath, ALocale: string; AScan: TAsWishScanService; const AProjectName, AProjectType: string);
var
  LSb: TStringBuilder;

  procedure AppendCategory(const ATitle, ABadgeClass: string;
    AFiles: TArray<string>);
  begin
    LSb.AppendLine('<h2><span class="badge ' + ABadgeClass + '">' +
      TAsWishRenderPages.HtmlEscape(ATitle) + '</span> ' + Length(AFiles).ToString + '</h2>');
    if Length(AFiles) = 0 then
      LSb.AppendLine('<p><em>' + TAsWishRenderPages.T(ALocale, 'No files in this category.', '此类别没有文件。') +
        '</em></p>')
    else
    begin
      LSb.AppendLine('<div class="file-list">');
      for var LFile in AFiles do
        LSb.AppendLine('<code>' + TAsWishRenderPages.HtmlEscape(LFile) + '</code>');
      LSb.AppendLine('</div>');
    end;
  end;

begin
  LSb := TStringBuilder.Create;
  try
    LSb.Append(TAsWishRenderPages.PageHeader(ALocale, TAsWishRenderPages.T(ALocale, 'Scan Report', '扫描报告')));

    LSb.AppendLine('<h1>' + TAsWishRenderPages.T(ALocale, 'Scan Report', '扫描报告') + ': ' +
      TAsWishRenderPages.HtmlEscape(AProjectName) + '</h1>');
    LSb.AppendLine('<p>' + TAsWishRenderPages.T(ALocale, 'Project type:', '项目类型：') +
      ' <strong>' + TAsWishRenderPages.HtmlEscape(AProjectType) + '</strong></p>');

    LSb.AppendLine('<h2>' + TAsWishRenderPages.T(ALocale, 'Summary', '汇总') + '</h2>');
    LSb.AppendLine('<div class="stat"><strong>' + AScan.TotalFiles.ToString +
      '</strong>' + TAsWishRenderPages.T(ALocale, 'Total files', '文件总数') + '</div>');
    LSb.AppendLine('<div class="stat"><strong>' + AScan.CategoryCount(fcDocuments).ToString +
      '</strong>' + TAsWishRenderPages.T(ALocale, 'Documents', '文档') + '</div>');
    LSb.AppendLine('<div class="stat"><strong>' + AScan.CategoryCount(fcCode).ToString +
      '</strong>' + TAsWishRenderPages.T(ALocale, 'Code', '代码') + '</div>');
    LSb.AppendLine('<div class="stat"><strong>' + AScan.CategoryCount(fcUI).ToString +
      '</strong>' + TAsWishRenderPages.T(ALocale, 'UI', '界面') + '</div>');
    LSb.AppendLine('<div class="stat"><strong>' + AScan.CategoryCount(fcConfig).ToString +
      '</strong>' + TAsWishRenderPages.T(ALocale, 'Config', '配置') + '</div>');
    LSb.AppendLine('<div class="stat"><strong>' + AScan.CategoryCount(fcAiRules).ToString +
      '</strong>' + TAsWishRenderPages.T(ALocale, 'AI Rules', 'AI 规则') + '</div>');

    AppendCategory(TAsWishRenderPages.T(ALocale, 'Documents', '文档'), 'badge-doc',
      AScan.GetFilesByCategory(fcDocuments));
    AppendCategory(TAsWishRenderPages.T(ALocale, 'Code', '代码'), 'badge-code',
      AScan.GetFilesByCategory(fcCode));
    AppendCategory(TAsWishRenderPages.T(ALocale, 'UI', '界面'), 'badge-ui',
      AScan.GetFilesByCategory(fcUI));
    AppendCategory(TAsWishRenderPages.T(ALocale, 'Config', '配置'), 'badge-config',
      AScan.GetFilesByCategory(fcConfig));
    AppendCategory(TAsWishRenderPages.T(ALocale, 'AI Rules', 'AI 规则'), 'badge-ai',
      AScan.GetFilesByCategory(fcAiRules));

    LSb.Append(PageFooter);

    TAsWishStoreService.AtomicWriteTextFile(TPath.Combine(ABasePath, 'scan-report.html'),
      LSb.ToString);
  finally
    LSb.Free;
  end;
end;

class procedure TAsWishRenderPages.RenderIndex(const ABasePath, ALocale: string; const AProjectName: string; ATotalFiles: Integer; AFunc, AModule, AView, AData: TList<TSpecNode>; AIssues: TList<TSpecIssue>; AHasDataTree: Boolean);
var
  LSb: TStringBuilder;
  LM: THealthMetrics;
  LConflicts: Integer;
  LHighShown, LIdx: Integer;
  LI: TSpecIssue;
  LSorted: TList<TSpecIssue>;
  LCovStr, LConfStr: string;
begin
  LSb := TStringBuilder.Create;
  LSorted := nil;
  try
    LSb.Append(TAsWishRenderPages.PageHeader(ALocale, TAsWishRenderPages.T(ALocale, 'Index', '索引')));
    LSb.AppendLine('<h1>AsWish: ' + TAsWishRenderPages.HtmlEscape(AProjectName) + '</h1>');
    LSb.AppendLine('<p>项目规格健康度看板（BUG-9）。</p>');

    // --- §2.3.1 文档健康度（4 stat 卡片）---
    LM := TAsWishRenderService.ComputeHealthMetrics(AFunc, AModule, AView, AData, AIssues);
    LConflicts := TAsWishRenderService.CountCrossTreeConflicts(AFunc, AModule, AView, AData);
    LCovStr := FormatFloat('0.0', LM.CoveragePct);
    LConfStr := FormatFloat('0', LM.AvgConfidence * 100.0);

    LSb.AppendLine('<h2>文档健康度</h2>');
    LSb.AppendLine('<div class="stat"><strong>' + LCovStr + '%</strong>覆盖率' +
      '<small style="display:block;color:#6c757d;">已确认节点占比。文档够不够 AI 开发用。</small></div>');
    LSb.AppendLine('<div class="stat"><strong>' + LConfStr + '%</strong>平均置信度' +
      '<small style="display:block;color:#6c757d;">low=30 / medium=70 / high=100</small></div>');
    LSb.AppendLine('<div class="stat"><strong>' + LM.DecisionBacklog.ToString +
      '</strong>决策积压<small style="display:block;color:#6c757d;">未决 issue 数（status=open）</small></div>');
    LSb.AppendLine('<div class="stat"><strong>' + LM.FogCount.ToString +
      '</strong>雾区数<small style="display:block;color:#6c757d;">处于迷雾中的节点（fog≠clear）</small></div>');

    // --- §2.3.2 高风险问题（top 5）---
    LSb.AppendLine('<h2>高风险问题</h2>');
    LSorted := TList<TSpecIssue>.Create;
    if AIssues <> nil then
      for LI in AIssues do
        if (LI.Status = issOpen) and ((LI.Severity = isCritical) or (LI.Severity = isHigh)) then
          LSorted.Add(LI);
    // sort by severity asc (critical=0 < high=1) so most severe first
    LSorted.Sort(TComparer<TSpecIssue>.Construct(
      function(const A, B: TSpecIssue): Integer
      begin
        Result := Ord(A.Severity) - Ord(B.Severity);
      end));
    LHighShown := 0;
    LSb.AppendLine('<ul style="padding-left: 0;">');
    for LIdx := 0 to LSorted.Count - 1 do
    begin
      if LHighShown >= 5 then Break;
      LI := LSorted[LIdx];
      Inc(LHighShown);
      LSb.AppendLine('<li class="problem"><span class="badge badge-conf-low">' +
        TAsWishRenderPages.HtmlEscape(TSpecEnums.IssueSeverityToStr(LI.Severity)) + '</span> ' +
        '<a href="problems.html">' + TAsWishRenderPages.HtmlEscape(LI.Title) + '</a>' +
        ' <code>' + TAsWishRenderPages.HtmlEscape(LI.Id) + '</code></li>');
    end;
    LSb.AppendLine('</ul>');
    if LHighShown = 0 then
      LSb.AppendLine('<p><em>当前无高风险未决问题。</em></p>');

    // --- §2.3.3 冲突摘要 ---
    LSb.AppendLine('<h2>冲突摘要</h2>');
    LSb.AppendLine('<p>跨树断引用：' + LConflicts.ToString + ' 处。' +
      ' <a href="problems.html">查看详情</a></p>');

    // --- §2.3.4 优化 Prompt 入口 ---
    LSb.AppendLine('<h2>优化 Prompt</h2>');
    LSb.AppendLine('<p>依据当前健康度导出一段优化 Prompt，拷给原 AI 工具优化底层文件（旁路工具原则）。</p>');
    LSb.AppendLine('<button class="btn-ticket" data-action="export-optimization-prompt">' +
      '导出优化 Prompt</button>');

    // --- 原有页面列表 ---
    LSb.AppendLine('<h2>Pages</h2>');
    LSb.AppendLine('<ul>');
    LSb.AppendLine('  <li><a href="scan-report.html">Scan Report</a> (' +
      ATotalFiles.ToString + ' files)</li>');
    LSb.AppendLine('  <li><a href="problems.html">Problems</a></li>');
    if TFile.Exists(TPath.Combine(ABasePath, 'bundles.html')) then
      LSb.AppendLine('  <li><a href="bundles.html">Bundles</a></li>');
    if TFile.Exists(TPath.Combine(ABasePath, 'evidence.html')) then
      LSb.AppendLine('  <li><a href="evidence.html">' +
        TAsWishRenderPages.T(ALocale, 'Evidence', '证据台账') + '</a></li>');
    if TFile.Exists(TPath.Combine(ABasePath, 'changeset-review.html')) then
      LSb.AppendLine('  <li><a href="changeset-review.html"><strong>' +
        TAsWishRenderPages.T(ALocale, 'ChangeSet Review (I said &rarr; AI understood &rarr; Decision)', '意图审阅与裁决（我说 &rarr; AI 理解 &rarr; 裁决）') + '</strong></a></li>');
    if TFile.Exists(TPath.Combine(ABasePath, 'visual-preview.html')) then
      LSb.AppendLine('  <li><a href="visual-preview.html"><strong>' +
        TAsWishRenderPages.T(ALocale, 'Visual Preview (Wireframe / UI Representation)', '视觉规格基线预览（结构线框）') + '</strong></a></li>');
    if TFile.Exists(TPath.Combine(ABasePath, 'difference.html')) then
      LSb.AppendLine('  <li><a href="difference.html"><strong>' +
        TAsWishRenderPages.T(ALocale, 'Structural Difference & Judgment', '结构差异与裁决（Difference / Judge）') + '</strong></a></li>');
    if TFile.Exists(TPath.Combine(ABasePath, 'decisions.html')) then
      LSb.AppendLine('  <li><a href="decisions.html"><strong>' +
        TAsWishRenderPages.T(ALocale, 'Requirement Decisions History', '需求决策历史留痕（Decisions History）') + '</strong></a></li>');
    LSb.AppendLine('  <li><a href="function-tree.html">Function Tree</a></li>');
    LSb.AppendLine('  <li><a href="module-tree.html">Module Tree</a></li>');
    LSb.AppendLine('  <li><a href="view-tree.html">View Tree</a></li>');
    // Only link data-tree.html when it was actually rendered; otherwise the
    // link 404s on non-Delphi projects (bugfix.md BUG-10).
    if AHasDataTree then
      LSb.AppendLine('  <li><a href="data-tree.html">Data Tree</a></li>');
    LSb.AppendLine('</ul>');

    // B' GUI Entry Point (Q4 Candidate B'): Express New Intent from blank / arbitrary node
    LSb.AppendLine('<div class="card card-i-said" style="margin-top:2em; border-left: 4px solid #3b82f6; padding: 1.2em; background: #f8fafc; border-radius: 6px;">');
    LSb.AppendLine('  <h2>' + TAsWishRenderPages.T(ALocale, 'Express New Intent (B'' Direct Entry Point)', '表达新意图（B'' 直达入口）') + '</h2>');
    LSb.AppendLine('  <p>' + TAsWishRenderPages.T(ALocale, 'Propose a new intent or revision to start the next iteration loop:', '提出新意图或修订诉求，开启下一轮迭代闭环：') + '</p>');
    LSb.AppendLine('  <div style="display:flex; gap: 10px; margin-bottom: 8px;">');
    LSb.AppendLine('    <input id="new-intent-node-id" type="text" placeholder="' + TAsWishRenderPages.T(ALocale, 'Target Node ID (or blank for root/new)', '目标节点 ID（或留空代表根/新建）') + '" style="flex:1; padding:6px; border:1px solid #cbd5e1; border-radius:4px;" />');
    LSb.AppendLine('    <select id="new-intent-tree" style="padding:6px; border:1px solid #cbd5e1; border-radius:4px;">');
    LSb.AppendLine('      <option value="function">Function Tree</option>');
    LSb.AppendLine('      <option value="view">View Tree</option>');
    LSb.AppendLine('      <option value="module">Module Tree</option>');
    LSb.AppendLine('      <option value="data">Data Tree</option>');
    LSb.AppendLine('    </select>');
    LSb.AppendLine('  </div>');
    LSb.AppendLine('  <textarea id="index-new-intent-input" class="form-textarea" style="width:100%; height:70px; padding:8px; border:1px solid #cbd5e1; border-radius:4px; box-sizing:border-box;" placeholder="' + TAsWishRenderPages.T(ALocale, 'Type your intent in natural language...', '使用自然语言输入意图...') + '"></textarea>');
    LSb.AppendLine('  <div style="margin-top:8px;">');
    LSb.AppendLine('    <button class="btn-choice btn-choice-input" style="background:#3b82f6; color:#fff; padding:6px 14px; border:none; border-radius:4px; cursor:pointer;" onclick="submitIndexNewIntent()">');
    LSb.AppendLine('      <span class="choice-key">[9]</span> ' + TAsWishRenderPages.T(ALocale, 'Submit New Intent', '提交新意图') + '');
    LSb.AppendLine('    </button>');
    LSb.AppendLine('  </div>');
    LSb.AppendLine('</div>');

    // JS Bridge: forward export-optimization-prompt clicks to the WebView2 host.
    // (Index page has no other data-action buttons, so a focused script suffices.
    // Falls back to a visible alert when opened in a regular browser.)
    LSb.AppendLine('<script>');
    LSb.AppendLine('(function() {');
    LSb.AppendLine('  var hasBridge = !!(window.chrome && window.chrome.webview && window.chrome.webview.postMessage);');
    LSb.AppendLine('  window.submitIndexNewIntent = function() {');
    LSb.AppendLine('    var txt = document.getElementById("index-new-intent-input").value.trim();');
    LSb.AppendLine('    if (!txt) { alert("Please enter your intent."); return; }');
    LSb.AppendLine('    var nodeId = document.getElementById("new-intent-node-id").value.trim();');
    LSb.AppendLine('    var tree = document.getElementById("new-intent-tree").value;');
    LSb.AppendLine('    if (hasBridge) {');
    LSb.AppendLine('      window.chrome.webview.postMessage(JSON.stringify({');
    LSb.AppendLine('        action: "changeset-submit",');
    LSb.AppendLine('        node_id: nodeId || "root",');
    LSb.AppendLine('        tree: tree,');
    LSb.AppendLine('        intent_text: txt');
    LSb.AppendLine('      }));');
    LSb.AppendLine('    } else {');
    LSb.AppendLine('      alert("Action: changeset-submit for " + (nodeId || "root") + " (" + tree + ")");');
    LSb.AppendLine('    }');
    LSb.AppendLine('  };');
    LSb.AppendLine('  document.addEventListener("click", function(e) {');
    LSb.AppendLine('    var t = e.target;');
    LSb.AppendLine('    if (!(t instanceof HTMLElement)) return;');
    LSb.AppendLine('    if (t.getAttribute("data-action") !== "export-optimization-prompt") return;');
    LSb.AppendLine('    if (t.classList.contains("posted")) return;');
    LSb.AppendLine('    if (hasBridge) {');
    LSb.AppendLine('      try { window.chrome.webview.postMessage(JSON.stringify({action: "export-optimization-prompt"})); }');
    LSb.AppendLine('      catch (err) { console.error("AsWish bridge:", err); return; }');
    LSb.AppendLine('      t.classList.add("posted");');
    LSb.AppendLine('      t.textContent = "✓ Prompt 已导出 (见 prompts/optimization-prompt.md)";');
    LSb.AppendLine('    } else {');
    LSb.AppendLine('      alert("AsWish bridge unavailable. Open this page inside AsWish to export the prompt.");');
    LSb.AppendLine('    }');
    LSb.AppendLine('  });');
    LSb.AppendLine('})();');
    LSb.AppendLine('</script>');

    LSb.Append(PageFooter);

    TAsWishStoreService.AtomicWriteTextFile(TPath.Combine(ABasePath, 'index.html'),
      LSb.ToString);
  finally
    LSb.Free;
    if LSorted <> nil then LSorted.Free;
  end;
end;

end.
