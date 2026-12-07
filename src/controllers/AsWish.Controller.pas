{ ============================================================================
  AsWish.Controller

  Coordinates the main workflow: open project → scan → generate .AsWish →
  refresh UI. Commands delegate to this controller.
  Thin facade over ScanRender + IntentChange workflows (WO-20261207-0110 P2).
  ============================================================================ }

unit AsWish.Controller;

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
  AsWish.Services.CandidateIngest,
  AsWish.Services.Snapshot,
  AsWish.Services.Difference,
  AsWish.Services.EvidenceCollector,
  AsWish.Services.VisualWorkflow,
  AsWish.Services.Commons,
  AsWish.Validation,
  AsWish.Models;

type
  /// <summary>What a change-set decision actually produced. The two-argument
  /// Boolean methods below stay for the four callers that only need success;
  /// this carries the ids a headless caller must print, so it no longer has
  /// to re-read the change set off disk to learn what was decided.</summary>
  TChangeSetDecisionResult = record
    Ok: Boolean;
    ChangeSetId: string;
    DecisionId: string;
    /// <summary>Only Accept fills these. Reject and Clarify leave them empty,
    ///  because they freeze nothing.</summary>
    BaselineId: string;
    BaselineSnapshot: string;
    UpdatedNodes: Integer;
  end;

  /// <summary>What ApplyBundleDecisions did. The GUI reads the outcome off
  ///  the status pane; a one-shot CLI process has no pane, so it must be
  ///  handed the ids and the list of rewritten trees instead of re-deriving
  ///  them by walking the four tree files again.</summary>
  TBundleApplyResult = record
    Ok: Boolean;
    /// <summary>Why not, as a short code the caller maps to its own wording:
    ///  'bundle-not-found' or 'bundle-no-nodes'.</summary>
    Failure: string;
    BundleId: string;
    BundleTitle: string;
    DecisionId: string;
    NodeCount: Integer;
    TreesTouched: TArray<string>;
  end;

  /// <summary>What a disk-first re-render produced. The GUI reads the counts
  ///  off the status pane; a one-shot CLI process has no pane, so it must be
  ///  handed the html path and the node totals instead of re-walking the four
  ///  tree files to print them.</summary>
  TRenderResult = record
    Ok: Boolean;
    HtmlPath: string;
    /// <summary>Scanned file count actually printed on the dashboard. This is
    ///  what used to diverge: a one-shot process never scanned, so the count
    ///  was silently zero.</summary>
    FileCount: Integer;
    FuncCount: Integer;
    ModuleCount: Integer;
    ViewCount: Integer;
    DataCount: Integer;
    /// <summary>Whether the data-tree file existed at all. The GUI's status
    ///  line keys off presence, not node count, and the wording must not move
    ///  because this path was refactored.</summary>
    HasDataTree: Boolean;
  end;

  /// <summary>What a visual-baseline confirmation produced. The decision id is
  ///  recorded inside the one-argument form and only reaches the status pane;
  ///  a headless caller prints it, so it has to be handed back.</summary>
  TVisualConfirmResult = record
    Ok: Boolean;
    /// <summary>Why not, as a short code the caller maps to its own wording:
    ///  'no-view-nodes'.</summary>
    Failure: string;
    BaselineId: string;
    DecisionId: string;
  end;

  /// <summary>One file a spec-validation pass looked at. Present is False when
  ///  the file was not there at all, which a caller reports differently from a
  ///  file that validated cleanly.</summary>
  TSpecFileValidation = record
    RelPath: string;
    Present: Boolean;
    ErrorCount: Integer;
    WarningCount: Integer;
    Errors: TArray<TValidationError>;
  end;

  /// <summary>What a spec-validation pass found. The Controller owns which
  ///  files get checked and in what order; the wording stays with the caller,
  ///  so the CLI's contract does not move because a status line exists.</summary>
  TSpecValidationResult = record
    Ok: Boolean;
    Files: TArray<TSpecFileValidation>;
    /// <summary>Errors across every file that was present. A missing file is
    ///  not an error, but it is not silently clean either -- the caller prints
    ///  it as skipped.</summary>
    function TotalErrors: Integer;
  end;

  /// <summary>What one candidate ingest did. The counts are what a caller
  ///  prints; the errors are the diagnostics it prints when it refuses the
  ///  batch. Failed is not a separate flag -- Ok is False exactly when the
  ///  batch was refused, and the caller decides what a refusal looks like.</summary>
  TIngestResult = record
    Ok: Boolean;
    Accepted: Integer;
    Rejected: Integer;
    Merged: Integer;
    Added: Integer;
    FogCleared: Integer;
    Errors: TArray<string>;
  end;

  /// <summary>What one generated change set produced. NodeFound is here
  ///  because an id that matches nothing used to yield a zeroed TSpecNode and
  ///  a change set describing a node that does not exist, reported as
  ///  success -- the same shape as a missing file being reported as clean.
  ///  The caller still decides what to do about it.</summary>
  TChangeSetResult = record
    Ok: Boolean;
    ChangeSetId: string;
    NodeId: string;
    NodeFound: Boolean;
    Tree: TTreeType;
    ChangePath: string;
    PromptPath: string;
    ItemsCount: Integer;
  end;

  TAsWishController = class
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
    FScanWF: TObject;
    FIntentWF: TObject;
    function GetScanFailed: Boolean;
    function GetDocsFiles: TArray<string>;
  public
    procedure LoadPersistedTrees;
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
      const AStatus: IShellStatusManager;
      const AContext: IShellContextManager;
      const ABus: IShellEventBus);

    procedure OpenProject(const APath: string);
    function InitializeProject(const APath: string): string;
    function ValidateSpecFiles(const AProjectPath: string): TSpecValidationResult;
    function IngestCandidateNodes(const AProjectPath,
      ACandidatePath: string): TIngestResult;
    function GenerateChangeSet(const AProjectPath, ANodeId, AIntentText: string;
      ATree: TTreeType): TChangeSetResult;
    procedure OpenAndScan(const APath: string);
    procedure RunScan;
    property ScanFailed: Boolean read GetScanFailed;
    procedure ExportPrompt;
    procedure GenerateB;
    procedure RenderAll;
    function RenderFromDisk: TRenderResult;
    procedure RefreshFromYaml;
    function RenderVisualPreviewPage: string;
    procedure CreateTicket(const ANodeId, ANodeTitle: string);
    procedure ExportOptimizationPrompt;
    function ComputeHealthMetricsFromDisk: THealthMetrics;
    procedure ApplyBundleDecisions(const AAction, ABundleId: string); overload;
    function ApplyBundleDecisions(const AAction, ABundleId,
      AOriginNote: string; out AResult: TBundleApplyResult): Boolean; overload;
    procedure PromotePendingDecisions; overload;
    function PromotePendingDecisions(out ATreesTouched: TArray<string>): Integer; overload;

    function SubmitUserIntent(const AIntent: TCandidateIntent): string; overload;
    function SubmitUserIntent(const ANodeId, AIntentText: string): string; overload;
    function SubmitUserIntent(const ANodeId: string; ATree: TTreeType;
      const AIntentText: string): string; overload;
    function SubmitUserIntent(const AIntentText: string;
      ATree: TTreeType = ttFunction): string; overload;
    function SubmitFrameRejection(const ARejectedNodeId: string;
      ARejectedTree: TTreeType; const AIntentText: string;
      const ATargetTree: TTreeType = ttFunction;
      const ATargetNodeId: string = ''): string;
    function ReviewChangeSet(const AChangeSetId: string = ''): string;
    function AcceptChangeSet(const AChangeSetId: string;
      const ARationale: string = ''): Boolean; overload;
    function AcceptChangeSet(const AChangeSetId: string;
      const ARationale: string; ALoadTreesFromDisk: Boolean;
      out AResult: TChangeSetDecisionResult): Boolean; overload;
    function RejectChangeSet(const AChangeSetId: string;
      const ARationale: string = ''): Boolean; overload;
    function RejectChangeSet(const AChangeSetId: string;
      const ARationale: string;
      out AResult: TChangeSetDecisionResult): Boolean; overload;
    function ClarifyChangeSet(const AChangeSetId: string;
      const AClarificationText: string): Boolean; overload;
    function ClarifyChangeSet(const AChangeSetId: string;
      const AClarificationText: string;
      out AResult: TChangeSetDecisionResult): Boolean; overload;
    function ListCandidateIntents: TArray<TCandidateIntent>;

    function VerifyBaseline(const ABaselineId: string): Boolean;
    function ListBaselines: TArray<TAsWishBaseline>;
    function ConfirmVisualBaseline(const ARationale: string = ''): string; overload;
    function ConfirmVisualBaseline(const ARationale, ADefaultOriginNote: string;
      out AResult: TVisualConfirmResult): Boolean; overload;
    function ConfirmVisualBaselineFromDecision(const ADecisionId: string): string;

    function CollectEvidence(const ABaselineId: string = ''): TArray<TSpecEvidence>;
    function ComputeDifference(const ABaselineId: string): TSpecDifferenceReport;
    function RecordDifferenceDecision(const ABaselineId, AAction,
      ARationale: string): string; overload;
    function RecordDifferenceDecision(const ABaselineId, AAction,
      ARationale: string; out AItemCount: Integer): string; overload;
    function EvolveBaseline(const ABaselineId, ANote: string;
      out ANewBaseline: TAsWishBaseline): string; overload;
    function EvolveBaseline(const ABaselineId, ANote: string;
      out ANewBaseline: TAsWishBaseline; out ADecisionId: string): string; overload;
    function ExportAgentHandoff(const ABaselineId: string = ''): string;
    function ExportRevisionHandoff(const ABaselineId, ADecisionId: string): string;
    function ListDecisions: TArray<TSpecDecision>;

    function ExtractCommonsLesson(const AChangeSetId: string;
      const ATakeaway: string = ''; AShareConsent: Boolean = False): TSpecCommonsLesson;

    destructor Destroy; override;
    function IsProjectOpen: Boolean;
    property ProjectService: TAsWishProjectService read FProjectService;
    property ScanService: TAsWishScanService read FScanService;
    property TreeBuilder: TAsWishTreeBuilder read FTreeBuilder;
    property Decisions: TAsWishDecisionsService read FDecisions;
    property LLM: TAsWishLLMService read FLLM;
    property Settings: TAsWishSettingsService read FSettings;
    property Commons: TAsWishCommonsService read FCommons;
    property SnapshotService: TAsWishSnapshotService read FSnapshot;
    property DocsFiles: TArray<string> read GetDocsFiles;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  AsWish.UI.Types,
  AsWish.Yaml.Writer,
  AsWish.Controller.ScanRender,
  AsWish.Controller.IntentChange;

function TSpecValidationResult.TotalErrors: Integer;
var
  LOne: TSpecFileValidation;
begin
  Result := 0;
  for LOne in Files do
    Inc(Result, LOne.ErrorCount);
end;

constructor TAsWishController.Create(
  AProjectService: TAsWishProjectService;
  AScanService: TAsWishScanService;
  ASpecStore: TAsWishStoreService;
  ARender: TAsWishRenderService;
  ATreeBuilder: TAsWishTreeBuilder;
  APrompts: TAsWishPromptService;
  ADecisions: TAsWishDecisionsService;
  ALLM: TAsWishLLMService;
  ASettings: TAsWishSettingsService;
  const AStatus: IShellStatusManager;
  const AContext: IShellContextManager;
  const ABus: IShellEventBus);
var
  LScan: TAsWishScanRenderWorkflow;
  LIntent: TAsWishIntentChangeWorkflow;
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
  FSnapshot := TAsWishSnapshotService.Create(FSpecStore);
  FCommons := TAsWishCommonsService.Create(FSpecStore);
  FStatus := AStatus;
  FContext := AContext;
  FBus := ABus;
  LScan := TAsWishScanRenderWorkflow.Create(
    FProjectService, FScanService, FSpecStore, FRender, FTreeBuilder,
    FPrompts, FDecisions, FLLM, FSettings, FSnapshot, FCommons,
    FStatus, FContext, FBus);
  LIntent := TAsWishIntentChangeWorkflow.Create(
    FProjectService, FScanService, FSpecStore, FRender, FTreeBuilder,
    FPrompts, FDecisions, FLLM, FSettings, FSnapshot, FCommons,
    FStatus, FContext, FBus);
  LScan.BindIntent(LIntent);
  LIntent.BindScan(LScan);
  FScanWF := LScan;
  FIntentWF := LIntent;
end;

destructor TAsWishController.Destroy;
begin
  TAsWishScanRenderWorkflow(FScanWF).Free;
  TAsWishIntentChangeWorkflow(FIntentWF).Free;
  FCommons.Free;
  FSnapshot.Free;
  inherited;
end;

function TAsWishController.GetScanFailed: Boolean;
begin
  Result := TAsWishScanRenderWorkflow(FScanWF).ScanFailed;
end;

function TAsWishController.GetDocsFiles: TArray<string>;
begin
  Result := TAsWishScanRenderWorkflow(FScanWF).DocsFiles;
end;

function TAsWishController.IsProjectOpen: Boolean;
begin
  Result := FProjectService.IsOpen;
end;

// Opening is the half of OpenAndScan that twenty commands need without a
// scan. It lives here, once, so those commands can share it instead of each
// rebuilding the services and re-deriving the order they must be initialised
// in -- which is how the CLI and the desktop app drifted apart.
// The "Opening project" announcement stays in OpenAndScan: a read-only command
// that only needs the project open should not narrate it.

procedure TAsWishController.OpenProject(const APath: string);
begin
  // Open project
  FProjectService.OpenProject(APath);
  FContext.SetProject(FProjectService.ProjectName, APath);

  // Initialize settings (docs path)
  FSettings.Initialize(APath);

  // Initialize spec store, render, prompts, and decisions services
  FSpecStore.Initialize(APath);
  FRender.Initialize(FProjectService.AsWishPath);
  FPrompts.Initialize(FProjectService.AsWishPath);
  FDecisions.Initialize(FProjectService.AsWishPath);
  FDecisions.Load;
end;

function TAsWishController.InitializeProject(const APath: string): string;
begin
  Result := '';
  // OpenProject owns the "does this directory exist" question and raising is
  // its contract; the CLI keeps its own guard so the message stays its own.
  OpenProject(APath);

  FSpecStore.CreateDirectoryStructure;
  FSpecStore.WriteEmptyTrees;
  FSpecStore.WriteProjectSpec(FProjectService.ProjectName, 'unknown', 0);
  FSpecStore.WriteGitIgnore;

  Result := FProjectService.AsWishPath;
  FStatus.Info('AsWish.Init', 'Initialized project: ' + Result);
end;

function TAsWishController.ValidateSpecFiles(
  const AProjectPath: string): TSpecValidationResult;
const
  TREE_FILES: TArray<string> = [
    'trees/function-tree.yaml', 'trees/module-tree.yaml',
    'trees/view-tree.yaml', 'trees/data-tree.yaml'];
var
  LValidator: TYamlValidator;
  LBase, LRel, LPath: string;
  LReport: TValidationReport;
  LFiles: TList<TSpecFileValidation>;
  LOne: TSpecFileValidation;
  LErr: TValidationError;
  LErrors: TList<TValidationError>;
begin
  Result := Default(TSpecValidationResult);
  // Only the store is needed, so only the store is initialised. See the
  // declaration note: opening a project would create the html directory.
  FSpecStore.Initialize(AProjectPath);
  LBase := FSpecStore.BasePath;

  LValidator := TYamlValidator.Create;
  LFiles := TList<TSpecFileValidation>.Create;
  try
    for LRel in TREE_FILES do
    begin
      LOne := Default(TSpecFileValidation);
      LOne.RelPath := LRel;
      LPath := TPath.Combine(LBase, LRel);
      if not TFile.Exists(LPath) then
      begin
        LFiles.Add(LOne);
        Continue;
      end;

      LOne.Present := True;
      LReport := LValidator.ValidateTreeFile(
        TFile.ReadAllText(LPath, TEncoding.UTF8));
      try
        LOne.ErrorCount := LReport.ErrorCount;
        LOne.WarningCount := LReport.WarningCount;
        LErrors := TList<TValidationError>.Create;
        try
          for LErr in LReport.Errors do
            LErrors.Add(LErr);
          LOne.Errors := LErrors.ToArray;
        finally
          LErrors.Free;
        end;
      finally
        LReport.Free;
      end;
      LFiles.Add(LOne);
    end;

    // issues/doc-issues.yaml is the one non-tree file this pass checks. The
    // separator is a forward slash on purpose: the caller prints this path
    // verbatim and has always printed it that way.
    LRel := 'issues/doc-issues.yaml';
    LPath := TPath.Combine(LBase, LRel);
    if TFile.Exists(LPath) then
    begin
      LOne := Default(TSpecFileValidation);
      LOne.RelPath := LRel;
      LOne.Present := True;
      LReport := LValidator.ValidateIssuesFile(
        TFile.ReadAllText(LPath, TEncoding.UTF8));
      try
        LOne.ErrorCount := LReport.ErrorCount;
        LOne.WarningCount := LReport.WarningCount;
        LErrors := TList<TValidationError>.Create;
        try
          for LErr in LReport.Errors do
            LErrors.Add(LErr);
          LOne.Errors := LErrors.ToArray;
        finally
          LErrors.Free;
        end;
      finally
        LReport.Free;
      end;
      LFiles.Add(LOne);
    end;

    Result.Files := LFiles.ToArray;
    Result.Ok := Result.TotalErrors = 0;
  finally
    LFiles.Free;
    LValidator.Free;
  end;
end;

function TAsWishController.IngestCandidateNodes(const AProjectPath,
  ACandidatePath: string): TIngestResult;
var
  LIngest: TAsWishCandidateIngest;
  LFunctions, LModules, LViews, LData: TList<TSpecNode>;
  LContent: string;
  LIngested: TCandidateIngestResult;
  LMerged: TMergeStats;
  LErrors: TList<string>;
begin
  Result := Default(TIngestResult);
  FSpecStore.Initialize(AProjectPath);

  LFunctions := FSpecStore.ReadTreeFile('trees/function-tree.yaml');
  LModules := FSpecStore.ReadTreeFile('trees/module-tree.yaml');
  LViews := FSpecStore.ReadTreeFile('trees/view-tree.yaml');
  LData := FSpecStore.ReadTreeFile('trees/data-tree.yaml');
  LIngest := TAsWishCandidateIngest.Create(FSpecStore);
  try
    LContent := TFile.ReadAllText(ACandidatePath, TEncoding.UTF8);
    LIngested := LIngest.Ingest(LContent, LFunctions, LModules, LViews, LData);
    try
      Result.Accepted := LIngested.Accepted.Count;
      Result.Rejected := LIngested.Rejected;
      if (LIngested.Errors.Count > 0) or (LIngested.Rejected > 0) then
      begin
        Result.Ok := False;
        LErrors := TList<string>.Create;
        try
          for var LErr in LIngested.Errors do
            LErrors.Add(LErr);
          Result.Errors := LErrors.ToArray;
        finally
          LErrors.Free;
        end;
        Exit;
      end;

      LMerged := LIngest.MergeInto(LIngested.Accepted,
        LFunctions, LModules, LViews, LData);
      Result.Merged := LMerged.Merged;
      Result.Added := LMerged.Added;
      Result.FogCleared := LMerged.FogCleared;

      // Write back only the trees the candidate actually touched. Writing all
      // four would rewrite (and re-stamp) files this batch had no business
      // changing.
      if LMerged.Merged + LMerged.Added > 0 then
      begin
        if LIngested.FuncNodes.Count > 0 then
          FSpecStore.WriteTreeFile('trees/function-tree.yaml', ttFunction, LFunctions);
        if LIngested.ModNodes.Count > 0 then
          FSpecStore.WriteTreeFile('trees/module-tree.yaml', ttModule, LModules);
        if LIngested.ViewNodes.Count > 0 then
          FSpecStore.WriteTreeFile('trees/view-tree.yaml', ttView, LViews);
        if LIngested.DataNodes.Count > 0 then
          FSpecStore.WriteTreeFile('trees/data-tree.yaml', ttData, LData);
      end;
      Result.Ok := True;
    finally
      LIngested.FreeOwned;
    end;
  finally
    LIngest.Free;
    LData.Free;
    LViews.Free;
    LModules.Free;
    LFunctions.Free;
  end;
end;

function TAsWishController.GenerateChangeSet(const AProjectPath, ANodeId,
  AIntentText: string; ATree: TTreeType): TChangeSetResult;
var
  LIngest: TAsWishCandidateIngest;
  LIntent: TCandidateIntent;
  LChangeSet: TChangeSet;
  LBundles: TList<TSemanticBundle>;
  LNodes: TList<TSpecNode>;
  LTargetNode: TSpecNode;
  LTreeFile: string;
  LAffected: TArray<TTreeType>;
  LCSId: string;
begin
  Result := Default(TChangeSetResult);
  Result.Tree := ATree;
  Result.NodeId := ANodeId;

  FSpecStore.Initialize(AProjectPath);
  FPrompts.Initialize(TPath.Combine(AProjectPath, '.AsWish'));

  LIntent := TCandidateIntent.CreateNew(ANodeId, ATree, AIntentText, 'human');

  LIngest := TAsWishCandidateIngest.Create(FSpecStore);
  try
    LBundles := FSpecStore.ReadBundlesFile('bundles.yaml');
    try
      // Read the target node off disk rather than off the builder. Nothing
      // here renders, so the builder would have to be filled first for no
      // benefit -- and overwriting it would destroy a GUI caller's live
      // state on a command that only writes two files.
      case ATree of
        ttFunction: LTreeFile := 'trees/function-tree.yaml';
        ttModule:   LTreeFile := 'trees/module-tree.yaml';
        ttView:     LTreeFile := 'trees/view-tree.yaml';
        ttData:     LTreeFile := 'trees/data-tree.yaml';
      end;
      LNodes := FSpecStore.ReadTreeFile(LTreeFile);
      try
        LTargetNode := Default(TSpecNode);
        for var LN in LNodes do
          if LN.Id = ANodeId then
          begin
            LTargetNode := LN;
            Break;
          end;

        Result.NodeFound := LTargetNode.Id = ANodeId;
        LAffected := LIngest.ComputeAffectedProjections(ANodeId, LBundles);

        LCSId := LIngest.GenerateNextChangeSetId(AProjectPath, ANodeId);
        LChangeSet := TChangeSet.CreateNew(LCSId, ANodeId, ATree, AIntentText, 'human');
        LChangeSet.AffectedProjections := LAffected;
        LChangeSet.Items := TArray<TChangeItem>.Create(
          TChangeItem.CreateItem(ANodeId, ATree, 'summary', LTargetNode.Summary,
            AIntentText, cstExplicit, 'Interpreted from human user intent'));

        Result.ChangeSetId := LCSId;
        Result.ItemsCount := Length(LChangeSet.Items);
        Result.ChangePath := LIngest.SaveChangeSet(AProjectPath, LChangeSet);
        Result.PromptPath := FPrompts.WriteChangeInterpretPrompt(LIntent, LTargetNode, LBundles);
        Result.Ok := True;
      finally
        LNodes.Free;
      end;
    finally
      LBundles.Free;
    end;
  finally
    LIngest.Free;
  end;
end;


procedure TAsWishController.OpenAndScan(const APath: string);
begin
  TAsWishScanRenderWorkflow(FScanWF).OpenAndScan(APath);
end;

procedure TAsWishController.RunScan;
begin
  TAsWishScanRenderWorkflow(FScanWF).RunScan;
end;

procedure TAsWishController.ExportPrompt;
begin
  TAsWishScanRenderWorkflow(FScanWF).ExportPrompt;
end;

procedure TAsWishController.GenerateB;
begin
  TAsWishScanRenderWorkflow(FScanWF).GenerateB;
end;

procedure TAsWishController.RenderAll;
begin
  TAsWishScanRenderWorkflow(FScanWF).RenderAll;
end;

function TAsWishController.RenderFromDisk: TRenderResult;
begin
  Result := TAsWishScanRenderWorkflow(FScanWF).RenderFromDisk;
end;

procedure TAsWishController.RefreshFromYaml;
begin
  TAsWishScanRenderWorkflow(FScanWF).RefreshFromYaml;
end;

function TAsWishController.RenderVisualPreviewPage: string;
begin
  Result := TAsWishScanRenderWorkflow(FScanWF).RenderVisualPreviewPage;
end;

procedure TAsWishController.CreateTicket(const ANodeId, ANodeTitle: string);
begin
  TAsWishScanRenderWorkflow(FScanWF).CreateTicket(ANodeId, ANodeTitle);
end;

procedure TAsWishController.ExportOptimizationPrompt;
begin
  TAsWishScanRenderWorkflow(FScanWF).ExportOptimizationPrompt;
end;

function TAsWishController.ComputeHealthMetricsFromDisk: THealthMetrics;
begin
  Result := TAsWishScanRenderWorkflow(FScanWF).ComputeHealthMetricsFromDisk;
end;

procedure TAsWishController.LoadPersistedTrees;
begin
  TAsWishIntentChangeWorkflow(FIntentWF).LoadPersistedTrees;
end;

procedure TAsWishController.PromotePendingDecisions;
begin
  TAsWishIntentChangeWorkflow(FIntentWF).PromotePendingDecisions;
end;

function TAsWishController.PromotePendingDecisions(out ATreesTouched: TArray<string>): Integer;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).PromotePendingDecisions(ATreesTouched);
end;

procedure TAsWishController.ApplyBundleDecisions(const AAction, ABundleId: string);
begin
  TAsWishIntentChangeWorkflow(FIntentWF).ApplyBundleDecisions(AAction, ABundleId);
end;

function TAsWishController.ApplyBundleDecisions(const AAction, ABundleId,
  AOriginNote: string; out AResult: TBundleApplyResult): Boolean;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ApplyBundleDecisions(
    AAction, ABundleId, AOriginNote, AResult);
end;

function TAsWishController.SubmitUserIntent(const AIntent: TCandidateIntent): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).SubmitUserIntent(AIntent);
end;

function TAsWishController.SubmitUserIntent(const ANodeId, AIntentText: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).SubmitUserIntent(ANodeId, AIntentText);
end;

function TAsWishController.SubmitUserIntent(const ANodeId: string; ATree: TTreeType;
  const AIntentText: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).SubmitUserIntent(ANodeId, ATree, AIntentText);
end;

function TAsWishController.SubmitUserIntent(const AIntentText: string;
  ATree: TTreeType): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).SubmitUserIntent(AIntentText, ATree);
end;

function TAsWishController.SubmitFrameRejection(const ARejectedNodeId: string;
  ARejectedTree: TTreeType; const AIntentText: string;
  const ATargetTree: TTreeType; const ATargetNodeId: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).SubmitFrameRejection(
    ARejectedNodeId, ARejectedTree, AIntentText, ATargetTree, ATargetNodeId);
end;

function TAsWishController.ReviewChangeSet(const AChangeSetId: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ReviewChangeSet(AChangeSetId);
end;

function TAsWishController.AcceptChangeSet(const AChangeSetId, ARationale: string): Boolean;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).AcceptChangeSet(AChangeSetId, ARationale);
end;

function TAsWishController.AcceptChangeSet(const AChangeSetId, ARationale: string;
  ALoadTreesFromDisk: Boolean; out AResult: TChangeSetDecisionResult): Boolean;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).AcceptChangeSet(
    AChangeSetId, ARationale, ALoadTreesFromDisk, AResult);
end;

function TAsWishController.RejectChangeSet(const AChangeSetId, ARationale: string): Boolean;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).RejectChangeSet(AChangeSetId, ARationale);
end;

function TAsWishController.RejectChangeSet(const AChangeSetId, ARationale: string;
  out AResult: TChangeSetDecisionResult): Boolean;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).RejectChangeSet(
    AChangeSetId, ARationale, AResult);
end;

function TAsWishController.ClarifyChangeSet(const AChangeSetId, AClarificationText: string): Boolean;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ClarifyChangeSet(
    AChangeSetId, AClarificationText);
end;

function TAsWishController.ClarifyChangeSet(const AChangeSetId, AClarificationText: string;
  out AResult: TChangeSetDecisionResult): Boolean;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ClarifyChangeSet(
    AChangeSetId, AClarificationText, AResult);
end;

function TAsWishController.ListCandidateIntents: TArray<TCandidateIntent>;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ListCandidateIntents;
end;

function TAsWishController.VerifyBaseline(const ABaselineId: string): Boolean;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).VerifyBaseline(ABaselineId);
end;

function TAsWishController.ListBaselines: TArray<TAsWishBaseline>;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ListBaselines;
end;

function TAsWishController.ConfirmVisualBaseline(const ARationale: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ConfirmVisualBaseline(ARationale);
end;

function TAsWishController.ConfirmVisualBaseline(const ARationale, ADefaultOriginNote: string;
  out AResult: TVisualConfirmResult): Boolean;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ConfirmVisualBaseline(
    ARationale, ADefaultOriginNote, AResult);
end;

function TAsWishController.ConfirmVisualBaselineFromDecision(const ADecisionId: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ConfirmVisualBaselineFromDecision(ADecisionId);
end;

function TAsWishController.CollectEvidence(const ABaselineId: string): TArray<TSpecEvidence>;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).CollectEvidence(ABaselineId);
end;

function TAsWishController.ComputeDifference(const ABaselineId: string): TSpecDifferenceReport;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ComputeDifference(ABaselineId);
end;

function TAsWishController.RecordDifferenceDecision(const ABaselineId, AAction,
  ARationale: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).RecordDifferenceDecision(
    ABaselineId, AAction, ARationale);
end;

function TAsWishController.RecordDifferenceDecision(const ABaselineId, AAction,
  ARationale: string; out AItemCount: Integer): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).RecordDifferenceDecision(
    ABaselineId, AAction, ARationale, AItemCount);
end;

function TAsWishController.EvolveBaseline(const ABaselineId, ANote: string;
  out ANewBaseline: TAsWishBaseline): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).EvolveBaseline(ABaselineId, ANote, ANewBaseline);
end;

function TAsWishController.EvolveBaseline(const ABaselineId, ANote: string;
  out ANewBaseline: TAsWishBaseline; out ADecisionId: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).EvolveBaseline(
    ABaselineId, ANote, ANewBaseline, ADecisionId);
end;

function TAsWishController.ExportAgentHandoff(const ABaselineId: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ExportAgentHandoff(ABaselineId);
end;

function TAsWishController.ExportRevisionHandoff(const ABaselineId, ADecisionId: string): string;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ExportRevisionHandoff(ABaselineId, ADecisionId);
end;

function TAsWishController.ListDecisions: TArray<TSpecDecision>;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ListDecisions;
end;

function TAsWishController.ExtractCommonsLesson(const AChangeSetId: string;
  const ATakeaway: string; AShareConsent: Boolean): TSpecCommonsLesson;
begin
  Result := TAsWishIntentChangeWorkflow(FIntentWF).ExtractCommonsLesson(
    AChangeSetId, ATakeaway, AShareConsent);
end;

end.
