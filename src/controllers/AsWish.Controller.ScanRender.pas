{ ============================================================================
  AsWish.Controller.ScanRender
  WO-20261207-0110 P2: scan / docs / render orchestration extracted from Controller.
 ============================================================================ }
unit AsWish.Controller.ScanRender;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  AsWish.UI.Intf,
  AsWish.Services.Project,
  AsWish.Services.Scan,
  AsWish.Services.SpecStore,
  AsWish.Services.Render,
  AsWish.Services.TreeBuilder,
  AsWish.Services.Prompts,
  AsWish.Services.Decisions,
  AsWish.Services.LLM,
  AsWish.Services.Settings,
  AsWish.Services.Commons,
  AsWish.Services.Snapshot,
  AsWish.Models,
  AsWish.Controller;

type
  TAsWishScanRenderWorkflow = class
  private
    FProjectService: TAsWishProjectService;
    FScanService: TAsWishScanService;
    FSpecStore: TAsWishStoreService;
    FRender: TAsWishRenderService;
    FTreeBuilder: TAsWishTreeBuilder;
    FPrompts: TAsWishPromptService;
    FDecisions: TAsWishDecisionsService;
    FLLM: TAsWishLLMService;
    FSettings: TAsWishSettingsService;
    FSnapshot: TAsWishSnapshotService;
    FCommons: TAsWishCommonsService;
    FStatus: IShellStatusManager;
    FContext: IShellContextManager;
    FBus: IShellEventBus;
    FDocsFiles: TArray<string>;
    FScanFailed: Boolean;
    FIntent: TObject;
    procedure ScanDocsFirst;
    procedure WriteDocsSummary;
    function DefogNodeById(const ANodeId: string): Boolean;
    function LoadIssuesForRender: TList<TSpecIssue>;
  public
    constructor Create(
      AProjectService: TAsWishProjectService;
      AScanService: TAsWishScanService;
      ASpecStore: TAsWishStoreService;
      ARender: TAsWishRenderService;
      ATreeBuilder: TAsWishTreeBuilder;
      APrompts: TAsWishPromptService;
      ADecisions: TAsWishDecisionsService;
      ALLM: TAsWishLLMService;
      ASettings: TAsWishSettingsService;
      ASnapshot: TAsWishSnapshotService;
      ACommons: TAsWishCommonsService;
      const AStatus: IShellStatusManager;
      const AContext: IShellContextManager;
      const ABus: IShellEventBus);
    procedure BindIntent(AIntent: TObject);
    procedure OpenAndScan(const APath: string);
    procedure RunScan;
    procedure ExportPrompt;
    procedure GenerateB;
    procedure RenderAll;
    function RenderFromDisk: TRenderResult;
    procedure RefreshFromYaml;
    function RenderVisualPreviewPage: string;
    procedure CreateTicket(const ANodeId, ANodeTitle: string);
    procedure ExportOptimizationPrompt;
    function ComputeHealthMetricsFromDisk: THealthMetrics;
    property ScanFailed: Boolean read FScanFailed;
    property DocsFiles: TArray<string> read FDocsFiles;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  AsWish.UI.Types,
  AsWish.Yaml.Writer,
  AsWish.Validation,
  AsWish.Services.CandidateIngest,
  AsWish.Controller.IntentChange;

constructor TAsWishScanRenderWorkflow.Create(
  AProjectService: TAsWishProjectService;
  AScanService: TAsWishScanService;
  ASpecStore: TAsWishStoreService;
  ARender: TAsWishRenderService;
  ATreeBuilder: TAsWishTreeBuilder;
  APrompts: TAsWishPromptService;
  ADecisions: TAsWishDecisionsService;
  ALLM: TAsWishLLMService;
  ASettings: TAsWishSettingsService;
  ASnapshot: TAsWishSnapshotService;
  ACommons: TAsWishCommonsService;
  const AStatus: IShellStatusManager;
  const AContext: IShellContextManager;
  const ABus: IShellEventBus);
begin
  inherited Create;
  FProjectService := AProjectService;
  FScanService := AScanService;
  FSpecStore := ASpecStore;
  FRender := ARender;
  FTreeBuilder := ATreeBuilder;
  FPrompts := APrompts;
  FDecisions := ADecisions;
  FLLM := ALLM;
  FSettings := ASettings;
  FSnapshot := ASnapshot;
  FCommons := ACommons;
  FStatus := AStatus;
  FContext := AContext;
  FBus := ABus;
end;

procedure TAsWishScanRenderWorkflow.BindIntent(AIntent: TObject);
begin
  FIntent := AIntent;
end;

procedure TAsWishScanRenderWorkflow.OpenAndScan(const APath: string);
begin
  FStatus.Info('AsWish', 'Opening project: ' + APath);
  FProjectService.OpenProject(APath);
  FContext.SetProject(FProjectService.ProjectName, APath);
  FSettings.Initialize(APath);
  FSpecStore.Initialize(APath);
  FRender.Initialize(FProjectService.AsWishPath);
  FPrompts.Initialize(FProjectService.AsWishPath);
  FDecisions.Initialize(FProjectService.AsWishPath);
  FDecisions.Load;

  // Run scan (includes docs-first reading)
  RunScan;
end;

procedure TAsWishScanRenderWorkflow.ExportPrompt;
begin
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  // The pack describes the source tree, so it must be built from one. This
  // method used to consume whatever state the last scan happened to leave
  // behind, which only worked because the desktop button is reachable after a
  // Visualize click -- the CLI's generate command, which opens the project and
  // exports in one go, got a pack saying "Type: unknown" and zero files.
  // ScanDirectory is in-memory and deterministic, so refreshing here is free
  // and makes both entry points produce the same pack.
  FScanService.ScanDirectory(FProjectService.ProjectPath);
  FProjectService.SetProjectType(FScanService.DetectProjectType);

  FPrompts.WriteContextPack(FScanService, FProjectService.ProjectName,
    FProjectService.ProjectType);
  FPrompts.WriteGenerationPrompt(FProjectService.ProjectName,
    FProjectService.ProjectType);

  FStatus.Info('AsWish.Prompts',
    'Exported prompts to ' + FProjectService.AsWishPath + '\prompts\');
end;

function TAsWishScanRenderWorkflow.LoadIssuesForRender: TList<TSpecIssue>;
begin
  Result := nil;
  if FProjectService.IsOpen then
    Result := FSpecStore.ReadIssuesFile('issues/doc-issues.yaml');
  if Result = nil then
    Result := TList<TSpecIssue>.Create;
end;

function TAsWishScanRenderWorkflow.DefogNodeById(const ANodeId: string): Boolean;

  // Search one tree; if the node is found and still has fog, advance its
  // FogState one step, write the node back, persist the owning tree file.
  // Returns True only when a defog actually happened.
  function TryDefog(ANodes: TList<TSpecNode>;
    const ARel: string; ATree: TTreeType): Boolean;
  var
    I: Integer;
    LN: TSpecNode;
  begin
    Result := False;
    if ANodes = nil then Exit;
    for I := 0 to ANodes.Count - 1 do
      if ANodes[I].Id = ANodeId then
      begin
        LN := ANodes[I];
        if LN.HasFogState and (LN.FogState <> AsWish.Models.fsClear) then
        begin
          LN.FogState := AsWish.Models.TSpecEnums.DefogOneStep(LN.FogState);
          LN.UpdatedAt := Now;
          ANodes[I] := LN;
          FSpecStore.WriteTreeFile(ARel, ATree, ANodes);
          Result := True;
        end;
        Exit;
      end;
  end;

begin
  Result := False;
  if not FProjectService.IsOpen then Exit;

  // Node ids are unique across trees; the first hit wins. A node already at
  // clear yields no defog, but the ticket was still created against it.
  Result := TryDefog(FTreeBuilder.FunctionNodes, 'trees/function-tree.yaml', ttFunction)
    or TryDefog(FTreeBuilder.ModuleNodes, 'trees/module-tree.yaml', ttModule)
    or TryDefog(FTreeBuilder.ViewNodes, 'trees/view-tree.yaml', ttView)
    or TryDefog(FTreeBuilder.DataNodes, 'trees/data-tree.yaml', ttData);
end;

procedure TAsWishScanRenderWorkflow.CreateTicket(const ANodeId, ANodeTitle: string);
var
  LIssues: TList<TSpecIssue>;
  LIssue: TSpecIssue;
  LMaxNum, LN: Integer;
  LId: string;
  LWriter: TYamlWriter;
  LReport: TValidationReport;
  LFoundNode: TSpecNode;
begin
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open - cannot create ticket');
    Exit;
  end;

  // Locate the fog node (value copy). Empty Id => not found.
  LFoundNode := FTreeBuilder.FindNodeById(ANodeId);
  if LFoundNode.Id = '' then
  begin
    FStatus.LogError('AsWish', 'Cannot create ticket: node not found: ' + ANodeId, '');
    Exit;
  end;

  // Build the ticket with research defaults (AFK-eligible exploration).
  // id = issue-<next ordinal>, deduped against existing issues.
  LIssues := FSpecStore.ReadIssuesFile('issues/doc-issues.yaml');
  try
    LMaxNum := 0;
    for var LExisting in LIssues do
    begin
      var LRest := LExisting.Id;
      if LRest.StartsWith('issue-', True) then
        LRest := LRest.Substring('issue-'.Length);
      if TryStrToInt(LRest, LN) and (LN > LMaxNum) then
        LMaxNum := LN;
    end;
    LId := 'issue-' + (LMaxNum + 1).ToString;

    LIssue := Default(TSpecIssue);
    LIssue.Id := LId;
    LIssue.Severity := AsWish.Models.isMedium;
    LIssue.IssueType := AsWish.Models.itResearchTicket;
    if ANodeTitle <> '' then
      LIssue.Title := 'Research: ' + ANodeTitle
    else
      LIssue.Title := 'Research: ' + ANodeId;
    LIssue.Description := 'Explore foggy requirement endpoint ' + ANodeId +
      ' and converge its fog state toward clear.';
    SetLength(LIssue.AffectedNodes, 1);
    LIssue.AffectedNodes[0] := ANodeId;
    LIssue.Status := AsWish.Models.issOpen;
    LIssue.HasRequiresHuman := True;
    LIssue.RequiresHuman := False; // research ticket is AFK-eligible by default
    LIssue.CreatedAt := Now;
    LIssue.UpdatedAt := Now;
    LIssues.Add(LIssue);

    // Validate the assembled YAML before persisting (BUG-11 step 1 layer).
    LWriter := TYamlWriter.Create;
    try
      LWriter.WriteIssuesFile(LIssues);
      var LYaml := LWriter.ToString;
      var LValidator := TYamlValidator.Create;
      try
        LReport := LValidator.ValidateIssuesFile(LYaml);
        if LReport.HasErrors then
        begin
          var LMsg := 'Ticket validation failed - not persisted: ';
          for var LR in LReport.Errors do
            if LR.Severity = vsError then
              LMsg := LMsg + LR.Rule + ' ';
          LMsg := TrimRight(LMsg);
          FStatus.LogError('AsWish', LMsg,
            TPath.Combine(FProjectService.AsWishPath, 'issues\doc-issues.yaml'));
          Exit;
        end;
      finally
        LValidator.Free;
      end;

      FSpecStore.WriteIssuesFile('issues/doc-issues.yaml', LIssues);
    finally
      LWriter.Free;
    end;
  finally
    LIssues.Free;
  end;

  // Defog the node one step + persist the owning tree.
  DefogNodeById(ANodeId);

  // Re-render so the Fog Map and Open Tickets reflect the new state.
  RenderAll;

  FStatus.Info('AsWish',
    'Created ticket ' + LId + ' for node ' + ANodeId +
    ' (defogged one step). See issues/doc-issues.yaml.');
end;

procedure TAsWishScanRenderWorkflow.ExportOptimizationPrompt;
var
  LIssues: TList<TSpecIssue>;
  LM: THealthMetrics;
  LConflicts: Integer;
  LDir, LPath: string;
  LSb: TStringBuilder;
begin
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open - cannot export prompt');
    Exit;
  end;

  // Compute metrics from the in-memory trees + persisted issues (same sources
  // as the index dashboard), so the prompt and the dashboard agree.
  LIssues := LoadIssuesForRender;
  LSb := TStringBuilder.Create;
  try
    LM := TAsWishRenderService.ComputeHealthMetrics(FTreeBuilder.FunctionNodes,
      FTreeBuilder.ModuleNodes, FTreeBuilder.ViewNodes,
      FTreeBuilder.DataNodes, LIssues);
    LConflicts := TAsWishRenderService.CountCrossTreeConflicts(FTreeBuilder.FunctionNodes,
      FTreeBuilder.ModuleNodes, FTreeBuilder.ViewNodes,
      FTreeBuilder.DataNodes);

    LSb.AppendLine('# AsWish 文档优化 Prompt');
    LSb.AppendLine;
    LSb.AppendLine('> 旁路工具原则：AsWish 只做诊断，不改源代码。把本 Prompt 拷给原 AI 开发工具，优化底层规格文件。');
    LSb.AppendLine;
    LSb.AppendLine('## 当前健康度快照');
    LSb.AppendLine('- 覆盖率（已确认节点占比）：' + FormatFloat('0.0', LM.CoveragePct) + '%');
    LSb.AppendLine('- 平均置信度：' + FormatFloat('0', LM.AvgConfidence * 100.0) + '%');
    LSb.AppendLine('- 决策积压（未决 issue 数）：' + LM.DecisionBacklog.ToString);
    LSb.AppendLine('- 雾区数：' + LM.FogCount.ToString);
    LSb.AppendLine('- 高风险未决 issue 数：' + LM.HighRiskOpen.ToString);
    LSb.AppendLine('- 跨树断引用：' + LConflicts.ToString + ' 处');
    LSb.AppendLine;
    LSb.AppendLine('## 优化目标');
    if LM.DecisionBacklog > 0 then
      LSb.AppendLine('- 处理积压决策：逐个 issue 给出结论并 close。当前积压 ' +
        LM.DecisionBacklog.ToString + ' 个。');
    if LM.FogCount > 0 then
      LSb.AppendLine('- 探索雾区：对 ' + LM.FogCount.ToString +
        ' 个迷雾节点补一个 research_ticket / prototype，把信息从迷雾拉到迷雾→清晰。');
    if LM.HighRiskOpen > 0 then
      LSb.AppendLine('- 优先处理 ' + LM.HighRiskOpen.ToString +
        ' 个高风险/critical issue（见 problems.html）。');
    if LConflicts > 0 then
      LSb.AppendLine('- 修复 ' + LConflicts.ToString +
        ' 处跨树断引用（模块树/视图树引用了不存在的节点）。');
    if LM.CoveragePct < 70.0 then
      LSb.AppendLine('- 提升覆盖率：当前仅 ' + FormatFloat('0.0', LM.CoveragePct) +
        '%，目标 ≥70%。补充已有节点的确认证据。');
    LSb.AppendLine;
    LSb.AppendLine('## 要求');
    LSb.AppendLine('1. 只改 .AsWish/ 下的规格文件（tree/issues/docs），不改源代码。');
    LSb.AppendLine('2. 每次改动后给出 diff 摘要，便于 AsWish 重新扫描对照。');
    LSb.AppendLine('3. 优先级：高风险 issue > 断引用 > 雾区 > 覆盖率/置信度。');

    LDir := TPath.Combine(FProjectService.AsWishPath, 'prompts');
    TDirectory.CreateDirectory(LDir);
    LPath := TPath.Combine(LDir, 'optimization-prompt.md');
    TAsWishStoreService.AtomicWriteTextFile(LPath, LSb.ToString);

    FStatus.Info('AsWish',
      'Exported optimization prompt to ' + LPath +
      ' (coverage=' + FormatFloat('0.0', LM.CoveragePct) +
      '% backlog=' + LM.DecisionBacklog.ToString + ')');
  finally
    LIssues.Free;
    LSb.Free;
  end;
end;

function TAsWishScanRenderWorkflow.ComputeHealthMetricsFromDisk: THealthMetrics;
var
  LFunc, LModule, LView, LData: TList<TSpecNode>;
  LIssues: TList<TSpecIssue>;
begin
  // No existence checks: ReadTreeFile and ReadIssuesFile already hand back an
  // empty list for a missing file, and the calculator treats empty and nil
  // the same. The CLI guarded every read individually, which read as care but
  // changed nothing.
  LFunc := FSpecStore.ReadTreeFile('trees/function-tree.yaml');
  LModule := FSpecStore.ReadTreeFile('trees/module-tree.yaml');
  LView := FSpecStore.ReadTreeFile('trees/view-tree.yaml');
  LData := FSpecStore.ReadTreeFile('trees/data-tree.yaml');
  LIssues := FSpecStore.ReadIssuesFile('issues/doc-issues.yaml');
  try
    Result := TAsWishRenderService.ComputeHealthMetrics(
      LFunc, LModule, LView, LData, LIssues);
  finally
    LIssues.Free;
    LData.Free;
    LView.Free;
    LModule.Free;
    LFunc.Free;
  end;
end;

procedure TAsWishScanRenderWorkflow.RenderAll;
begin
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  try
    FRender.RenderScanReport(FScanService, FProjectService.ProjectName,
      FProjectService.ProjectType);
    var LIssuesR := LoadIssuesForRender;
    try
      FRender.RenderStandardPages(FProjectService.ProjectName,
        FScanService.TotalFiles, FTreeBuilder.FunctionNodes,
        FTreeBuilder.ModuleNodes, FTreeBuilder.ViewNodes,
        FTreeBuilder.DataNodes, LIssuesR, FSpecStore);
    finally
      LIssuesR.Free;
    end;
    // Render active ChangeSet review page if present
    var LIngestR := TAsWishCandidateIngest.Create(FSpecStore);
    try
      var LCSR := LIngestR.LoadChangeSet(FProjectService.ProjectPath, '');
      if LCSR.Id <> '' then
        FRender.RenderChangeSetReviewPage(LCSR, FTreeBuilder.FunctionNodes, FProjectService.ProjectName);
    finally
      LIngestR.Free;
    end;

    // Render deterministic Visual Preview wireframe (WO-20260830-0028)
    FRender.RenderVisualPreview(FTreeBuilder.ViewNodes, FProjectService.ProjectName);

    // Render requirement decisions history page (WO-20260905-0029)
    FRender.RenderDecisionsPage(TAsWishIntentChangeWorkflow(FIntent).ListDecisions, FProjectService.ProjectName);

    FStatus.Info('AsWish.Render',
      'Re-rendered HTML to ' + FProjectService.AsWishPath + '\html\');
  except
    on E: Exception do
      FStatus.LogError('AsWish.Render', 'Render failed: ' + E.Message, E.ClassName);
  end;
end;

function TAsWishScanRenderWorkflow.RenderFromDisk: TRenderResult;
var
  LFunc, LModule, LView, LData: TList<TSpecNode>;
begin
  Result := Default(TRenderResult);
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  LFunc := nil;
  LModule := nil;
  LView := nil;
  LData := nil;
  try
    try
      // The dashboard prints a scanned-file count, and a process that only
      // re-renders never scanned -- so it used to print 0, or (in the CLI's
      // own copy of this code) a node total mislabelled as files.
      // ScanDirectory is in-memory and deterministic, so measuring here is
      // free and makes both surfaces print the real number. Only done when
      // nothing was measured yet, so the GUI does not rescan on every click.
      if FScanService.TotalFiles = 0 then
      begin
        FScanService.ScanDirectory(FProjectService.ProjectPath);
        FProjectService.SetProjectType(FScanService.DetectProjectType);
      end;

      LFunc := FSpecStore.ReadTreeFile('trees/function-tree.yaml');
      LModule := FSpecStore.ReadTreeFile('trees/module-tree.yaml');
      LView := FSpecStore.ReadTreeFile('trees/view-tree.yaml');
      if TFile.Exists(TPath.Combine(FProjectService.AsWishPath, 'trees\data-tree.yaml')) then
        LData := FSpecStore.ReadTreeFile('trees/data-tree.yaml');

      // Reload path: data tree presence follows the loaded LData, not
      // FTreeBuilder (which may be stale here); RenderStandardPages derives it
      // the same way from an empty list.
      var LIssuesR := LoadIssuesForRender;
      try
        FRender.RenderStandardPages(FProjectService.ProjectName,
          FScanService.TotalFiles, LFunc, LModule, LView, LData, LIssuesR,
          FSpecStore);
      finally
        LIssuesR.Free;
      end;

      Result.HtmlPath := TPath.Combine(FProjectService.AsWishPath, 'html');
      Result.FileCount := FScanService.TotalFiles;
      Result.FuncCount := LFunc.Count;
      Result.ModuleCount := LModule.Count;
      Result.ViewCount := LView.Count;
      if LData <> nil then
      begin
        Result.DataCount := LData.Count;
        Result.HasDataTree := True;
      end;
      Result.Ok := True;
    except
      on E: Exception do
        FStatus.LogError('AsWish.Render', 'RefreshFromYaml failed: ' + E.Message,
          E.ClassName);
    end;
  finally
    LFunc.Free;
    LModule.Free;
    LView.Free;
    LData.Free;
  end;
end;

procedure TAsWishScanRenderWorkflow.RefreshFromYaml;
var
  LResult: TRenderResult;
  LMsg: string;
begin
  LResult := RenderFromDisk;
  if not LResult.Ok then
    Exit;

  LMsg := Format('Refreshed HTML from YAML: %d func / %d module / %d view',
    [LResult.FuncCount, LResult.ModuleCount, LResult.ViewCount]);
  if LResult.HasDataTree then
    LMsg := LMsg + Format(' / %d data nodes.', [LResult.DataCount])
  else
    LMsg := LMsg + '.';
  FStatus.Info('AsWish.Render', LMsg);
end;

function TAsWishScanRenderWorkflow.RenderVisualPreviewPage: string;
begin
  Result := '';
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;
  // The builder is the source of truth everywhere else in the app; a one-shot
  // process must have loaded it, or this would draw an empty wireframe over
  // the real page -- the same defect class as #21.
  FRender.RenderVisualPreview(FTreeBuilder.ViewNodes, FProjectService.ProjectName);
  Result := TPath.Combine(FProjectService.AsWishPath, 'html\visual-preview.html');
  FStatus.Info('AsWish.Render', 'Rendered visual preview -> ' + Result);
end;

procedure TAsWishScanRenderWorkflow.GenerateB;
begin
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  if not FLLM.IsAvailable then
  begin
    FStatus.Warning('AsWish.LLM',
      'LLM not configured. Configure it in AsWish settings (LLM tab) or ' +
      'use Export Prompt to copy the prompt to your external AI tool.');
    Exit;
  end;

  // Run async to avoid blocking UI
  FStatus.TaskStart('llm-gen', 'AsWish.LLM',
    'Calling LLM to generate B (this may take 10-60 seconds)...');

  var LLLMRef := FLLM; // capture before thread
  var LAsWishPath := FProjectService.AsWishPath;

  TThread.CreateAnonymousThread(
    procedure
    var
      LContextPath: string;
      LPrompt: string;
      LResult: TAsWishLLMResult;
      LStatus: IShellStatusManager;
      LCandidatePath: string;
    begin
      LStatus := FStatus; // capture
      LCandidatePath := TPath.Combine(LAsWishPath, 'llm\candidate-output.yaml');
      LContextPath := TPath.Combine(LAsWishPath, 'prompts\context-pack.md');

      try
        if TFile.Exists(LContextPath) then
          LPrompt := TFile.ReadAllText(LContextPath, TEncoding.UTF8)
        else
        begin
          var LErrProc: TThreadProcedure :=
            procedure
            begin
              LStatus.LogError('AsWish.LLM',
                'Context pack not found. Run scan first.', LContextPath);
              LStatus.TaskFinish('llm-gen', 'Failed: no context pack');
            end;
          TThread.Synchronize(nil, LErrProc);
          Exit;
        end;

        LResult := LLLMRef.Generate(LPrompt);

        var LQueueProc: TThreadProcedure :=
          procedure
          begin
            // Ensure llm directory exists
            var LDir := TPath.GetDirectoryName(LCandidatePath);
            if not TDirectory.Exists(LDir) then
              TDirectory.CreateDirectory(LDir);

            if LResult.Success then
            begin
              TAsWishStoreService.AtomicWriteTextFile(LCandidatePath, LResult.Content);
              // BUG-8 close the loop: ingest candidate through the strongly-
              // typed sandbox, merge into live trees, persist, and re-render.
              // All on the UI thread (we are inside TThread.Queue). Failure
              // here must not unwind the already-written candidate - log and
              // let the user RefreshFromYaml manually as a fallback.
              try
                var LCand := TAsWishCandidateIngest.Create(FSpecStore);
                try
                  var LIngest := LCand.Ingest(LResult.Content,
                    FTreeBuilder.FunctionNodes, FTreeBuilder.ModuleNodes,
                    FTreeBuilder.ViewNodes, FTreeBuilder.DataNodes);
                  try
                    var LStats := LCand.MergeInto(LIngest.Accepted,
                      FTreeBuilder.FunctionNodes, FTreeBuilder.ModuleNodes,
                      FTreeBuilder.ViewNodes, FTreeBuilder.DataNodes);

                    // Persist the merged trees so disk matches memory and a
                    // later RefreshFromYaml / next session sees the same state.
                    FSpecStore.WriteTreeFile('trees/function-tree.yaml',
                      ttFunction, FTreeBuilder.FunctionNodes);
                    FSpecStore.WriteTreeFile('trees/module-tree.yaml',
                      ttModule, FTreeBuilder.ModuleNodes);
                    FSpecStore.WriteTreeFile('trees/view-tree.yaml',
                      ttView, FTreeBuilder.ViewNodes);
                    if LIngest.DataNodes.Count > 0 then
                      FSpecStore.WriteTreeFile('trees/data-tree.yaml',
                        ttData, FTreeBuilder.DataNodes);

                    // Fog convergence + re-render from the updated memory trees.
                    RenderAll;

                    LStatus.TaskFinish('llm-gen',
                      Format('LLM done %dms (in/out %d/%d). Ingested %d nodes: %d merged, %d added, %d fog cleared; rejected %d, %d warnings.',
                        [LResult.DurationMs, LResult.InputTokens,
                         LResult.OutputTokens, LIngest.Accepted.Count,
                         LStats.Merged, LStats.Added, LStats.FogCleared,
                         LIngest.Rejected, LIngest.Warnings.Count]));
                  finally
                    LIngest.FreeOwned;
                  end;
                finally
                  LCand.Free;
                end;
              except
                on E: Exception do
                begin
                  LStatus.LogError('AsWish.Candidate',
                    'Candidate ingest/merge failed: ' + E.Message, E.ClassName);
                  LStatus.TaskFinish('llm-gen',
                    Format('LLM done %dms but ingest failed: %s (candidate saved at %s)',
                      [LResult.DurationMs, E.Message, LCandidatePath]));
                end;
              end;
            end
            else
            begin
              LStatus.LogError('AsWish.LLM', 'LLM call failed', LResult.ErrorMessage);
              LStatus.TaskFinish('llm-gen', 'Failed: ' + LResult.ErrorMessage);
            end;
          end;
        TThread.Queue(nil, LQueueProc);
      except
        on E: Exception do
        begin
          var LMsg := E.Message;
          var LExProc: TThreadProcedure :=
            procedure
            begin
              LStatus.LogError('AsWish.LLM', 'LLM exception', LMsg);
              LStatus.TaskFinish('llm-gen', 'Failed: ' + LMsg);
            end;
          TThread.Queue(nil, LExProc);
        end;
      end;
    end).Start;
end;

procedure TAsWishScanRenderWorkflow.ScanDocsFirst;
var
  LDocsPath: string;
  LSkipped: Integer;
begin
  LDocsPath := FSettings.DocsFullPath;
  if not TDirectory.Exists(LDocsPath) then
  begin
    FStatus.Info('AsWish.Docs', 'No docs directory found at ' + LDocsPath);
    FDocsFiles := nil;
    Exit;
  end;

  FStatus.Progress('scan', 'AsWish.Docs', 5, 'Reading docs from ' + LDocsPath);

  // Prune IGNORED_DIRS plus docs-only 'evidence' dumps (not global IGNORED_DIRS).
  FDocsFiles := TAsWishScanService.CollectFilesPruned(LDocsPath,
    ['.md', '.txt'], LSkipped, ['evidence']);

  FStatus.Progress('scan', 'AsWish.Docs', 15,
    Format('Found %d docs (skipped %d ignored dirs)',
      [Length(FDocsFiles), LSkipped]));
end;

procedure TAsWishScanRenderWorkflow.WriteDocsSummary;
var
  LSb: TStringBuilder;
  LOutPath: string;

  function ReadFirstLineTitle(const AFile: string): string;
  var
    LReader: TStreamReader;
    LLine: string;
  begin
    Result := '';
    LReader := TStreamReader.Create(AFile, TEncoding.UTF8, True, 4096);
    try
      if not LReader.EndOfStream then
      begin
        LLine := LReader.ReadLine.Trim;
        if LLine.StartsWith('#') then
          LLine := LLine.Trim(['#']).Trim;
        Result := LLine;
      end;
    finally
      LReader.Free;
    end;
  end;
begin
  if Length(FDocsFiles) = 0 then Exit;

  LSb := TStringBuilder.Create;
  try
    LSb.AppendLine('version: "1.0"');
    LSb.AppendLine('docs_path: "' + FSettings.DocsFullPath.Replace('\', '/') + '"');
    LSb.AppendLine('count: ' + Length(FDocsFiles).ToString);
    LSb.AppendLine('files:');

    for var LFile in FDocsFiles do
    begin
      var LRoot := FSettings.DocsFullPath;
      if not LFile.StartsWith(LRoot, True) then Continue;
      var LRelPath := LFile.Substring(Length(LRoot) + 1);
      LSb.AppendLine('  - path: "' + LRelPath.Replace('\', '/') + '"');
      LSb.AppendLine('    name: "' + ExtractFileName(LFile) + '"');

      // Stream only the first line (<=4KB buffer) - never ReadAllLines.
      try
        LSb.AppendLine('    title: "' + ReadFirstLineTitle(LFile) + '"');
      except
        LSb.AppendLine('    title: ""');
      end;
    end;

    LOutPath := TPath.Combine(FProjectService.AsWishPath, 'docs-summary.yaml');
    TAsWishStoreService.AtomicWriteTextFile(LOutPath, LSb.ToString);
  finally
    LSb.Free;
  end;
end;

procedure TAsWishScanRenderWorkflow.RunScan;
begin
  // Cleared up front so a caller reading ScanFailed after a run that never
  // happened (no project open) does not inherit the previous run's failure.
  FScanFailed := False;
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  var LPath := FProjectService.ProjectPath;
  FStatus.TaskStart('scan', 'AsWish.Scan', 'Scanning ' + LPath);

  try
    // Step 1: Read docs directory first
    ScanDocsFirst;

    // Step 2: Full project scan
    FStatus.Progress('scan', 'AsWish.Scan', 30, 'Scanning project files...');
    FScanService.ScanDirectory(LPath);
    FStatus.Progress('scan', 'AsWish.Scan', 40,
      'Classified ' + FScanService.TotalFiles.ToString + ' files');

    // Step 3: Detect project type. The scan service owns this: the desktop app
    // used to carry its own copy, which reported "unknown" for code it could
    // not name where the CLI reported "mixed", so a repository's recorded type
    // depended on which entry point scanned it.
    var LType := FScanService.DetectProjectType;
    FProjectService.SetProjectType(LType);
    FStatus.Progress('scan', 'AsWish.Scan', 50,
      'Detected project type: ' + LType);

    // Step 4: Write .AsWish structure
    FSpecStore.CreateDirectoryStructure;
    FCommons.SeedCommonsLessonsIfEmpty;
    FStatus.Progress('scan', 'AsWish.Scan', 55, 'Writing .AsWish...');
    FSpecStore.WriteScanReport(FScanService);
    FSpecStore.WriteProjectSpec(FProjectService.ProjectName, LType, 0);
    FSpecStore.WriteEmptyTrees;
    FSpecStore.WriteGitIgnore;

    // Write docs summary
    WriteDocsSummary;

    // Step 5: Build trees from scan
    FTreeBuilder.BuildFromScan(FScanService, FProjectService.ProjectName,
      FProjectService.ProjectPath);
    FStatus.Progress('scan', 'AsWish.Scan', 70,
      Format('Building trees (%d modules, %d views, %d data)',
        [FTreeBuilder.ModuleNodes.Count,
         FTreeBuilder.ViewNodes.Count,
         FTreeBuilder.DataNodes.Count]));

    // Degradation must be reported, not buried: a code-page fallback means the
    // excerpts for those files are best-effort decodes, and a disambiguated
    // evidence id is not the id the source file would have produced. The CLI
    // printed both of these; the desktop app said nothing.
    var LNonUtf8 := FTreeBuilder.NonUtf8Files;
    if Length(LNonUtf8) > 0 then
      FStatus.Warning('AsWish.Scan',
        Format('%d file(s) are not UTF-8 and were read with a code-page ' +
          'fallback; their excerpts may be lossy: %s',
          [Length(LNonUtf8), string.Join(', ', LNonUtf8)]));
    if FTreeBuilder.EvidenceIdCollisions > 0 then
      FStatus.Warning('AsWish.Scan',
        Format('%d evidence id collision(s) were disambiguated with a ' +
          'numeric suffix', [FTreeBuilder.EvidenceIdCollisions]));

    // Write populated trees
    FSpecStore.WriteTreeFile('trees/function-tree.yaml', ttFunction,
      FTreeBuilder.FunctionNodes);
    FSpecStore.WriteTreeFile('trees/module-tree.yaml', ttModule,
      FTreeBuilder.ModuleNodes);
    FSpecStore.WriteTreeFile('trees/view-tree.yaml', ttView,
      FTreeBuilder.ViewNodes);
    if FTreeBuilder.DataNodes.Count > 0 then
      FSpecStore.WriteTreeFile('trees/data-tree.yaml', ttData,
        FTreeBuilder.DataNodes);
    FSpecStore.WriteEvidenceFile('evidence/source-evidence.yaml',
      FTreeBuilder.EvidenceList);
    // The evidence catalog has to be rendered before the tree pages so the
    // evidence ids they print resolve to a real anchor. RenderAll and
    // RefreshFromYaml deliberately do not repeat this: they re-render from
    // in-memory state, and the page written here stays on disk.
    FRender.RenderEvidencePage(FTreeBuilder.EvidenceList,
      FProjectService.ProjectName);

    // Step 6: Render HTML
    FStatus.Progress('scan', 'AsWish.Scan', 85, 'Rendering HTML...');
    FRender.RenderScanReport(FScanService, FProjectService.ProjectName, LType);
    var LIssuesR := LoadIssuesForRender;
    try
      FRender.RenderStandardPages(FProjectService.ProjectName,
        FScanService.TotalFiles, FTreeBuilder.FunctionNodes,
        FTreeBuilder.ModuleNodes, FTreeBuilder.ViewNodes,
        FTreeBuilder.DataNodes, LIssuesR, FSpecStore);
    finally
      LIssuesR.Free;
    end;
    // Step 6b: Render decisions and difference pages (WO-20260905-0029)
    var LDecList := TAsWishIntentChangeWorkflow(FIntent).ListDecisions;
    if Length(LDecList) > 0 then
      FRender.RenderDecisionsPage(LDecList, FProjectService.ProjectName);

    var LBaselines := FSnapshot.ListBaselines;
    if Length(LBaselines) > 0 then
    begin
      try
        TAsWishIntentChangeWorkflow(FIntent).ComputeDifference(LBaselines[High(LBaselines)].BaselineId);
      except
        on E: Exception do
          FStatus.Warning('AsWish.Scan', 'Initial difference computation skipped: ' + E.Message);
      end;
    end;

    // Step 7: Generate prompts
    FStatus.Progress('scan', 'AsWish.Scan', 95, 'Generating LLM prompts...');
    FPrompts.WriteContextPack(FScanService, FProjectService.ProjectName, LType);
    FPrompts.WriteGenerationPrompt(FProjectService.ProjectName, LType);

    FStatus.Progress('scan', 'AsWish.Scan', 100, 'Done');
    FStatus.TaskFinish('scan',
      Format('Scan complete: %d files (%d docs, %d code, %d ui, %d config, %d ai_rules) | %d docs in docs/',
        [FScanService.TotalFiles,
         FScanService.CategoryCount(fcDocuments),
         FScanService.CategoryCount(fcCode),
         FScanService.CategoryCount(fcUI),
         FScanService.CategoryCount(fcConfig),
         FScanService.CategoryCount(fcAiRules),
         Length(FDocsFiles)]));

    // Notify UI to refresh
    var LEvent: TDeepShellEvent;
    LEvent := Default(TDeepShellEvent);
    LEvent.Kind := sekProjectOpened;
    LEvent.Context := FContext.Current;
    FBus.Publish(LEvent);
    FScanFailed := False;
  except
    on E: Exception do
    begin
      FScanFailed := True;
      FStatus.LogError('AsWish.Scan', 'Scan failed: ' + E.Message, E.ClassName);
      FStatus.TaskFinish('scan', 'Scan failed');
    end;
  end;
end;

end.
