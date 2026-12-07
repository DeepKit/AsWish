{ ============================================================================
  AsWish.Controller.IntentChange
  WO-20261207-0110 P2: intent / change-set / baseline / difference orchestration.
 ============================================================================ }
unit AsWish.Controller.IntentChange;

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
  TAsWishIntentChangeWorkflow = class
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
    FScan: TObject;
    function ApplyAllTreeTransitions: TArray<string>;
    procedure ReloadInMemoryTrees;
    function AcceptChangeSetCore(const AChangeSetId, ARationale: string;
      ALoadTreesFromDisk: Boolean;
      out AResult: TChangeSetDecisionResult): Boolean;
    function ApplyBundleDecisionsCore(const AAction, ABundleId,
      AOriginNote: string; out AResult: TBundleApplyResult): Boolean;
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
    procedure BindScan(AScan: TObject);
    procedure LoadPersistedTrees;
    procedure PromotePendingDecisions; overload;
    function PromotePendingDecisions(out ATreesTouched: TArray<string>): Integer; overload;
    procedure ApplyBundleDecisions(const AAction, ABundleId: string); overload;
    function ApplyBundleDecisions(const AAction, ABundleId,
      AOriginNote: string; out AResult: TBundleApplyResult): Boolean; overload;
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
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  AsWish.UI.Types,
  AsWish.Yaml.Writer,
  AsWish.Services.CandidateIngest,
  AsWish.Services.EvidenceCollector,
  AsWish.Services.Difference,
  AsWish.Services.VisualWorkflow,
  AsWish.Controller.ScanRender;

constructor TAsWishIntentChangeWorkflow.Create(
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

procedure TAsWishIntentChangeWorkflow.BindScan(AScan: TObject);
begin
  FScan := AScan;
end;

procedure TAsWishIntentChangeWorkflow.PromotePendingDecisions;
var
  LIgnored: TArray<string>;
begin
  PromotePendingDecisions(LIgnored);
end;

function TAsWishIntentChangeWorkflow.PromotePendingDecisions(
  out ATreesTouched: TArray<string>): Integer;
var
  LCount: Integer;
begin
  ATreesTouched := TArray<string>.Create();
  Result := 0;
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  try
    LCount := FDecisions.PromotePending;
    if LCount = 0 then
    begin
      FStatus.Info('AsWish.Decisions', 'No pending decisions to promote.');
      Exit;
    end;

    FStatus.Info('AsWish.Decisions',
      Format('Promoted %d pending decision(s) to formal decisions.', [LCount]));

    // Reported before the transition pass, not after: the except below swallows
    // the failure so the desktop shell carries on, and a caller that only
    // learned the count afterwards would report 0 for decisions that really
    // were promoted.
    Result := LCount;

    // Apply state machine transitions to all trees
    ATreesTouched := ApplyAllTreeTransitions;
    ReloadInMemoryTrees;
  except
    on E: Exception do
      FStatus.LogError('AsWish.Decisions',
        'Promote failed: ' + E.Message, E.ClassName);
  end;
end;

procedure TAsWishIntentChangeWorkflow.ReloadInMemoryTrees;
var
  LFunc, LModule, LView, LData: TList<TSpecNode>;
begin
  LFunc := FSpecStore.ReadTreeFile('trees/function-tree.yaml');
  LModule := FSpecStore.ReadTreeFile('trees/module-tree.yaml');
  LView := FSpecStore.ReadTreeFile('trees/view-tree.yaml');
  LData := FSpecStore.ReadTreeFile('trees/data-tree.yaml');
  try
    FTreeBuilder.FunctionNodes.Clear;
    FTreeBuilder.FunctionNodes.AddRange(LFunc);
    FTreeBuilder.ModuleNodes.Clear;
    FTreeBuilder.ModuleNodes.AddRange(LModule);
    FTreeBuilder.ViewNodes.Clear;
    FTreeBuilder.ViewNodes.AddRange(LView);
    FTreeBuilder.DataNodes.Clear;
    FTreeBuilder.DataNodes.AddRange(LData);
  finally
    LData.Free;
    LView.Free;
    LModule.Free;
    LFunc.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.ApplyAllTreeTransitions: TArray<string>;
var
  LTreeNames: TArray<string>;
  LTouched: TList<string>;
begin
  LTreeNames := TArray<string>.Create(
    'trees/function-tree.yaml', 'trees/module-tree.yaml',
    'trees/view-tree.yaml', 'trees/data-tree.yaml');
  LTouched := TList<string>.Create;
  try
    for var LTree in LTreeNames do
    begin
      if not TFile.Exists(TPath.Combine(FProjectService.AsWishPath, LTree)) then Continue;

      // Read and write back transitions inline
      var LNodes := FSpecStore.ReadTreeFile(LTree);
      try
        if LNodes <> nil then
        begin
          if LNodes.Count = 0 then
            // Empty tree (e.g. no view nodes in a backend-only project):
            // nothing to transition, nothing to write back.
            Continue;
          FDecisions.ApplyNodeStatusTransitions(LTree, LNodes);
          FSpecStore.WriteTreeFile(LTree, LNodes[0].Tree, LNodes);
          LTouched.Add(LTree);
        end;
      finally
        LNodes.Free;
      end;
    end;
    Result := LTouched.ToArray;
  finally
    LTouched.Free;
  end;
end;

procedure TAsWishIntentChangeWorkflow.ApplyBundleDecisions(
  const AAction, ABundleId: string);
var
  LResult: TBundleApplyResult;
begin
  if not ApplyBundleDecisionsCore(AAction, ABundleId,
    'Recorded via WebView2 JS Bridge (batch review)', LResult) then
  begin
    // Delphi case needs an ordinal selector, so this is a chain, not a case.
    if LResult.Failure = 'no-project' then
      FStatus.Warning('AsWish', 'No project open — cannot review bundles')
    else if LResult.Failure = 'bad-action' then
      FStatus.LogError('AsWish', 'Unknown bundle action: ' + AAction, '')
    else if LResult.Failure = 'bundle-not-found' then
      FStatus.LogError('AsWish', 'Bundle not found: ' + ABundleId, '')
    else if LResult.Failure = 'bundle-no-nodes' then
      FStatus.LogError('AsWish',
        'Bundle has no anchored nodes: ' + ABundleId, '');
  end
  else
    FStatus.Info('AsWish',
      Format('%s bundle %s (%d nodes): %s',
        [IfThen(AAction = 'bundle-accept', 'Accepted', 'Rejected'),
         LResult.BundleId, LResult.NodeCount, LResult.DecisionId]));
end;

function TAsWishIntentChangeWorkflow.ApplyBundleDecisions(const AAction, ABundleId,
  AOriginNote: string; out AResult: TBundleApplyResult): Boolean;
begin
  Result := ApplyBundleDecisionsCore(AAction, ABundleId, AOriginNote, AResult);
end;

function TAsWishIntentChangeWorkflow.ApplyBundleDecisionsCore(const AAction, ABundleId,
  AOriginNote: string; out AResult: TBundleApplyResult): Boolean;
var
  LBundles: TList<TSemanticBundle>;
  LFound: Boolean;
  LDecisionType: TDecisionType;
  LDecId: string;
begin
  AResult := Default(TBundleApplyResult);
  AResult.BundleId := ABundleId;

  if not FProjectService.IsOpen then
  begin
    AResult.Failure := 'no-project';
    Exit(False);
  end;

  if (AAction <> 'bundle-accept') and (AAction <> 'bundle-reject') then
  begin
    AResult.Failure := 'bad-action';
    Exit(False);
  end;

  LBundles := FSpecStore.ReadBundlesFile('bundles.yaml');
  try
    LFound := False;
    for var LB in LBundles do
    begin
      if LB.Id <> ABundleId then Continue;
      LFound := True;
      if Length(LB.NodeIds) = 0 then
      begin
        AResult.Failure := 'bundle-no-nodes';
        Exit(False);
      end;

      if AAction = 'bundle-accept' then
        LDecisionType := dtConfirm
      else
        LDecisionType := dtReject;

      // One formal human decision covering every anchored node; status set
      // immediately so ApplyAllTreeTransitions sees it (same flow as
      // PromotePendingDecisions for node-confirm/node-reject).
      LDecId := FDecisions.AddDecision(LDecisionType,
        (IfThen(AAction = 'bundle-accept', 'Accept bundle: ',
          'Reject bundle: ') + LB.Title),
        AAction + ' (bundle: ' + ABundleId + ')',
        AOriginNote, LB.NodeIds);
      if AAction = 'bundle-accept' then
        FDecisions.AcceptDecision(LDecId)
      else
        FDecisions.RejectDecision(LDecId);

      AResult.TreesTouched := ApplyAllTreeTransitions;
      // Disk-first pass leaves the in-memory builder trees stale; reload
      // them so TAsWishScanRenderWorkflow(FScan).RenderAll / FindNodeById reflect the new state.
      ReloadInMemoryTrees;
      TAsWishScanRenderWorkflow(FScan).RenderAll;

      AResult.Ok := True;
      AResult.BundleTitle := LB.Title;
      AResult.DecisionId := LDecId;
      AResult.NodeCount := Length(LB.NodeIds);
      Exit(True);
    end;

    if not LFound then
      AResult.Failure := 'bundle-not-found';
    Result := False;
  finally
    LBundles.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.SubmitUserIntent(const AIntent: TCandidateIntent): string;
var
  LIngest: TAsWishCandidateIngest;
  LChangeSet: TChangeSet;
  LBundles: TList<TSemanticBundle>;
  LTargetNode, LRejectedNode: TSpecNode;
  LTreeNodes, LRejTreeNodes: TList<TSpecNode>;
  LAffected: TArray<TTreeType>;
  LItems: TList<TChangeItem>;
  LChangePath, LPromptPath: string;
  LCSId: string;
  procedure AddAffected(ATree: TTreeType);
  var
    LFound: Boolean;
  begin
    LFound := False;
    for var LT in LAffected do
      if LT = ATree then
      begin
        LFound := True;
        Break;
      end;
    if not LFound then
    begin
      SetLength(LAffected, Length(LAffected) + 1);
      LAffected[High(LAffected)] := ATree;
    end;
  end;
  function GetNodesForTree(ATree: TTreeType): TList<TSpecNode>;
  begin
    case ATree of
      ttFunction: Result := FTreeBuilder.FunctionNodes;
      ttModule:   Result := FTreeBuilder.ModuleNodes;
      ttView:     Result := FTreeBuilder.ViewNodes;
      ttData:     Result := FTreeBuilder.DataNodes;
    else
      Result := nil;
    end;
  end;
begin
  Result := '';
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  LIngest := TAsWishCandidateIngest.Create(FSpecStore);
  try
    LIngest.SaveCandidateIntent(FProjectService.ProjectPath, AIntent);

    LBundles := FSpecStore.ReadBundlesFile('bundles.yaml');
    try
      LTargetNode := Default(TSpecNode);
      if AIntent.NodeId <> '' then
      begin
        LTreeNodes := GetNodesForTree(AIntent.Tree);
        if LTreeNodes <> nil then
          for var LN in LTreeNodes do
            if LN.Id = AIntent.NodeId then
            begin
              LTargetNode := LN;
              Break;
            end;
        LAffected := LIngest.ComputeAffectedProjections(AIntent.NodeId, LBundles);
      end
      else
        SetLength(LAffected, 0);

      LItems := TList<TChangeItem>.Create;
      try
        if AIntent.IsFrameRejection then
        begin
          LRejTreeNodes := GetNodesForTree(AIntent.RejectedTree);
          LRejectedNode := Default(TSpecNode);
          if LRejTreeNodes <> nil then
            for var LN in LRejTreeNodes do
              if LN.Id = AIntent.RejectedNodeId then
              begin
                LRejectedNode := LN;
                Break;
              end;

          AddAffected(AIntent.RejectedTree);
          AddAffected(AIntent.Tree);

          LCSId := LIngest.GenerateNextChangeSetId(FProjectService.ProjectPath, 'reframe-' + AIntent.RejectedNodeId);
          LChangeSet := TChangeSet.CreateFrameRejection(LCSId, AIntent.RejectedNodeId, AIntent.RejectedTree,
            AIntent.UserIntent, AIntent.NodeId, AIntent.Tree, AIntent.Author);

          // Item 1: mark rejected frame as frame_rejected
          LItems.Add(TChangeItem.CreateItem(AIntent.RejectedNodeId, AIntent.RejectedTree,
            'status', TSpecEnums.NodeStatusToStr(LRejectedNode.Status), 'frame_rejected',
            cstExplicit, 'Frame rejected by human: ' + AIntent.UserIntent));

          // Item 2: attach new higher-level intent to target projection / upstream node
          if AIntent.NodeId <> '' then
            LItems.Add(TChangeItem.CreateItem(AIntent.NodeId, AIntent.Tree,
              'user_intent', LTargetNode.UserIntent, AIntent.UserIntent,
              cstExplicit, 'Higher-level intent from human reframe'))
          else
            LItems.Add(TChangeItem.CreateItem('', AIntent.Tree,
              'user_intent', '', AIntent.UserIntent,
              cstExplicit, 'Higher-level unanchored intent from human reframe'));
        end
        else if AIntent.NodeId = '' then
        begin
          AddAffected(AIntent.Tree);
          LCSId := LIngest.GenerateNextChangeSetId(FProjectService.ProjectPath, 'unanchored');
          LChangeSet := TChangeSet.CreateNew(LCSId, '', AIntent.Tree, AIntent.UserIntent, AIntent.Author);
          LItems.Add(TChangeItem.CreateItem('', AIntent.Tree,
            'user_intent', '', AIntent.UserIntent,
            cstExplicit, 'Unanchored human user intent'));
        end
        else
        begin
          AddAffected(AIntent.Tree);
          LCSId := LIngest.GenerateNextChangeSetId(FProjectService.ProjectPath, AIntent.NodeId);
          LChangeSet := TChangeSet.CreateNew(LCSId, AIntent.NodeId, AIntent.Tree, AIntent.UserIntent, AIntent.Author);
          LItems.Add(TChangeItem.CreateItem(AIntent.NodeId, AIntent.Tree,
            'summary', LTargetNode.Summary, AIntent.UserIntent,
            cstExplicit, 'Interpreted from human user intent'));
        end;

        LChangeSet.AffectedProjections := LAffected;
        LChangeSet.Items := LItems.ToArray;
      finally
        LItems.Free;
      end;

      LChangePath := LIngest.SaveChangeSet(FProjectService.ProjectPath, LChangeSet);
      LPromptPath := FPrompts.WriteChangeInterpretPrompt(AIntent, LTargetNode, LBundles);

      // Render the 4-layer review surface
      FRender.RenderChangeSetReviewPage(LChangeSet, FTreeBuilder.FunctionNodes, FProjectService.ProjectName);

      Result := LCSId;
      FStatus.Info('AsWish.ChangeSet', Format('Created ChangeSet %s; Prompt saved at %s',
        [LCSId, LPromptPath]));
    finally
      LBundles.Free;
    end;
  finally
    LIngest.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.SubmitUserIntent(const ANodeId, AIntentText: string): string;
begin
  Result := SubmitUserIntent(TCandidateIntent.CreateNew(ANodeId, ttFunction, AIntentText, 'human'));
end;

function TAsWishIntentChangeWorkflow.SubmitUserIntent(const ANodeId: string;
  ATree: TTreeType; const AIntentText: string): string;
begin
  Result := SubmitUserIntent(TCandidateIntent.CreateNew(ANodeId, ATree, AIntentText, 'human'));
end;

function TAsWishIntentChangeWorkflow.SubmitUserIntent(const AIntentText: string;
  ATree: TTreeType): string;
begin
  Result := SubmitUserIntent(TCandidateIntent.CreateUnanchored(ATree, AIntentText, 'human'));
end;

function TAsWishIntentChangeWorkflow.SubmitFrameRejection(const ARejectedNodeId: string;
  ARejectedTree: TTreeType; const AIntentText: string;
  const ATargetTree: TTreeType; const ATargetNodeId: string): string;
begin
  Result := SubmitUserIntent(TCandidateIntent.CreateFrameRejection(ARejectedNodeId,
    ARejectedTree, AIntentText, ATargetNodeId, ATargetTree, 'human'));
end;

function TAsWishIntentChangeWorkflow.ReviewChangeSet(const AChangeSetId: string): string;
var
  LIngest: TAsWishCandidateIngest;
  LCS: TChangeSet;
  LMatches: TArray<TSpecCommonsLesson>;
  LWarningMsg: string;
  LNodeIds: TArray<string>;
begin
  Result := '';
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  LIngest := TAsWishCandidateIngest.Create(FSpecStore);
  try
    LCS := LIngest.LoadChangeSet(FProjectService.ProjectPath, AChangeSetId);
    if LCS.Id = '' then
    begin
      Result := 'No change set found.';
      Exit;
    end;

    SetLength(LNodeIds, Length(LCS.Items) + 1);
    LNodeIds[0] := LCS.IntentNodeId;
    for var I := 0 to High(LCS.Items) do
      LNodeIds[I + 1] := LCS.Items[I].TargetNodeId;

    LMatches := FCommons.FindMatchingLessons(LCS.RawUserIntent + ' ' + LCS.IntentNodeId, LNodeIds);
    LWarningMsg := '';
    if Length(LMatches) > 0 then
    begin
      if SameText(LMatches[0].AnchorKind, 'narrative') then
        LWarningMsg := Format('历史经验：同类分叉曾错在 %s（%s） [源自实践总结，非可复核记录]',
          [LMatches[0].Title, LMatches[0].Id])
      else
        LWarningMsg := Format('历史经验：同类分叉曾错在 %s（%s）',
          [LMatches[0].Title, LMatches[0].Id]);
    end;

    FRender.RenderChangeSetReviewPage(LCS, FTreeBuilder.FunctionNodes, FProjectService.ProjectName, LWarningMsg);
    Result := LIngest.FormatChangeSetReviewSummary(LCS, FTreeBuilder.FunctionNodes);
    if LWarningMsg <> '' then
      Result := Result + sLineBreak + '[Difference Commons Warning]' + sLineBreak + LWarningMsg + sLineBreak;
  finally
    LIngest.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.ExtractCommonsLesson(const AChangeSetId: string;
  const ATakeaway: string; AShareConsent: Boolean): TSpecCommonsLesson;
var
  LIngest: TAsWishCandidateIngest;
  LCS: TChangeSet;
  LDec: TSpecDecision;
  LDiff: TSpecDifferenceReport;
  LBaselines: TArray<TAsWishBaseline>;
begin
  Result := Default(TSpecCommonsLesson);
  if not FProjectService.IsOpen then Exit;

  LIngest := TAsWishCandidateIngest.Create(FSpecStore);
  try
    LCS := LIngest.LoadChangeSet(FProjectService.ProjectPath, AChangeSetId);
    if LCS.Id = '' then Exit;

    LDec := Default(TSpecDecision);
    if FDecisions <> nil then
      for var LD in FDecisions.Decisions do
        if LD.ChangeSetId = AChangeSetId then
        begin
          LDec := LD;
          Break;
        end;

    LDiff := Default(TSpecDifferenceReport);
    LBaselines := FSnapshot.ListBaselines;
    // F-2: Reverse lookup Baseline via Decision lineage (Lineage.ChangeSetId or DecisionId)
    for var LB in LBaselines do
    begin
      if (LDec.ChangeSetId <> '') and (LB.Lineage.ChangeSetId = LDec.ChangeSetId) then
      begin
        LDiff.BaselineId := LB.BaselineId;
        Break;
      end
      else if (LDec.Id <> '') and (LB.DecisionId = LDec.Id) then
      begin
        LDiff.BaselineId := LB.BaselineId;
        Break;
      end;
    end;

    Result := FCommons.ExtractLessonFromChangeSet(LCS, LDec, LDiff, ATakeaway);
    // WO-20260924-0049 P-4: consent is applied before the single atomic
    // write so the yaml on disk is correct in one pass (no double write).
    Result.PublishConsent := AShareConsent;
    FCommons.SaveLessonDraft(Result);
    FStatus.Info('AsWish.Commons', Format('Extracted lesson draft: %s (%s)', [Result.Id, Result.Title]));
  finally
    LIngest.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.AcceptChangeSet(const AChangeSetId, ARationale: string): Boolean;
var
  LResult: TChangeSetDecisionResult;
begin
  Result := AcceptChangeSetCore(AChangeSetId, ARationale, False, LResult);
end;

function TAsWishIntentChangeWorkflow.AcceptChangeSet(const AChangeSetId, ARationale: string;
  ALoadTreesFromDisk: Boolean;
  out AResult: TChangeSetDecisionResult): Boolean;
begin
  Result := AcceptChangeSetCore(AChangeSetId, ARationale, ALoadTreesFromDisk, AResult);
end;

procedure TAsWishIntentChangeWorkflow.LoadPersistedTrees;
var
  LFunc, LMod, LView, LData: TList<TSpecNode>;

  procedure Replace(ADst: TList<TSpecNode>; ASrc: TList<TSpecNode>);
  begin
    ADst.Clear;
    if ASrc = nil then Exit;
    for var LN in ASrc do
      ADst.Add(LN);
    // The nodes now live in the builder's list, which frees them; releasing
    // the container here would double-free the nodes it still points at.
    ASrc.Free;
  end;

begin
  LFunc := FSpecStore.ReadTreeFile('trees/function-tree.yaml');
  LMod := FSpecStore.ReadTreeFile('trees/module-tree.yaml');
  LView := FSpecStore.ReadTreeFile('trees/view-tree.yaml');
  LData := FSpecStore.ReadTreeFile('trees/data-tree.yaml');
  try
    Replace(FTreeBuilder.FunctionNodes, LFunc);
    Replace(FTreeBuilder.ModuleNodes, LMod);
    Replace(FTreeBuilder.ViewNodes, LView);
    Replace(FTreeBuilder.DataNodes, LData);
  except
    // A partially moved set would leave the builder owning nodes the freed
    // containers still reference. Nothing is recoverable here, so let the
    // caller see the failure rather than continue on half-loaded trees.
    if LFunc <> nil then LFunc.Free;
    if LMod <> nil then LMod.Free;
    if LView <> nil then LView.Free;
    if LData <> nil then LData.Free;
    raise;
  end;
end;

function TAsWishIntentChangeWorkflow.AcceptChangeSetCore(const AChangeSetId, ARationale: string;
  ALoadTreesFromDisk: Boolean;
  out AResult: TChangeSetDecisionResult): Boolean;
var
  LIngest: TAsWishCandidateIngest;
  LCS: TChangeSet;
  LDecId: string;
  LDec: TSpecDecision;
  LStats: TMergeStats;
begin
  AResult := Default(TChangeSetDecisionResult);
  Result := False;
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  LIngest := TAsWishCandidateIngest.Create(FSpecStore);
  try
    LCS := LIngest.LoadChangeSet(FProjectService.ProjectPath, AChangeSetId);
    if LCS.Id = '' then
    begin
      FStatus.LogError('AsWish.ChangeSet', 'ChangeSet not found: ' + AChangeSetId, '');
      Exit;
    end;
    AResult.ChangeSetId := LCS.Id;

    // Idempotency guard: an already-accepted ChangeSet must not be re-applied
    // (duplicate tree mutations, duplicate decision refs, duplicate Baselines).
    // The prior decision and its baseline are reported back, because a caller
    // with no status pane has to be able to say what already happened.
    var LPriorAccepted := FDecisions.FindAcceptedByChangeSet(AChangeSetId);
    if Length(LPriorAccepted) > 0 then
    begin
      AResult.Ok := True;
      AResult.DecisionId := LPriorAccepted[0].Id;
      AResult.UpdatedNodes := 0;
      for var LExisting in FSnapshot.ListBaselines do
        if LExisting.DecisionId = LPriorAccepted[0].Id then
        begin
          AResult.BaselineId := LExisting.BaselineId;
          AResult.BaselineSnapshot := LExisting.SnapshotName;
          Break;
        end;
      FStatus.Info('AsWish.ChangeSet', Format('ChangeSet %s already accepted (Decision %s); skipping duplicate application',
        [AChangeSetId, LPriorAccepted[0].Id]));
      Result := True;
      Exit;
    end;

    // A one-shot process has no live builder, so the trees it must apply to
    // are the ones on disk. Without this the builder is empty and the
    // write-back below would overwrite the Canonical Spec with empty trees.
    if ALoadTreesFromDisk then
      LoadPersistedTrees;

    // Record formal decision
    LDecId := FDecisions.RecordChangeSetDecision(LCS, rsAccepted, ARationale);
    LDec := FDecisions.FindById(LDecId);
    AResult.DecisionId := LDecId;

    // Apply to live memory trees
    LStats := LIngest.ApplyChangeSet(LCS, LDec,
      FTreeBuilder.FunctionNodes, FTreeBuilder.ModuleNodes,
      FTreeBuilder.ViewNodes, FTreeBuilder.DataNodes);
    AResult.UpdatedNodes := LStats.Merged;

    // Write updated trees back to disk (Canonical Spec)
    FSpecStore.WriteTreeFile('trees/function-tree.yaml', ttFunction, FTreeBuilder.FunctionNodes);
    FSpecStore.WriteTreeFile('trees/module-tree.yaml', ttModule, FTreeBuilder.ModuleNodes);
    FSpecStore.WriteTreeFile('trees/view-tree.yaml', ttView, FTreeBuilder.ViewNodes);
    FSpecStore.WriteTreeFile('trees/data-tree.yaml', ttData, FTreeBuilder.DataNodes);

    // Freeze resulting Canonical Spec state into immutable Accepted Baseline (WO-20260830-0027E)
    var LParentBaseId := '';
    var LExistingBaselines := FSnapshot.ListBaselines;
    if Length(LExistingBaselines) > 0 then
      LParentBaseId := LExistingBaselines[0].BaselineId;

    var LBaseline: TAsWishBaseline;
    var LBaseId := FSnapshot.CreateBaseline(LDec, LCS,
      FTreeBuilder.FunctionNodes, FTreeBuilder.ModuleNodes,
      FTreeBuilder.ViewNodes, FTreeBuilder.DataNodes, LBaseline,
      '', '', LParentBaseId);
    AResult.BaselineId := LBaseId;
    AResult.BaselineSnapshot := LBaseline.SnapshotName;

    // Re-render
    TAsWishScanRenderWorkflow(FScan).RenderAll;

    AResult.Ok := True;
    FStatus.Info('AsWish.ChangeSet', Format('Accepted %s -> Decision %s recorded; Baseline %s frozen; %d nodes updated in Canonical Spec',
      [LCS.Id, LDecId, LBaseId, LStats.Merged]));
    Result := True;
  finally
    LIngest.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.RejectChangeSet(const AChangeSetId, ARationale: string): Boolean;
var
  LResult: TChangeSetDecisionResult;
begin
  Result := RejectChangeSet(AChangeSetId, ARationale, LResult);
end;

function TAsWishIntentChangeWorkflow.RejectChangeSet(const AChangeSetId, ARationale: string;
  out AResult: TChangeSetDecisionResult): Boolean;
var
  LIngest: TAsWishCandidateIngest;
  LCS: TChangeSet;
  LDecId: string;
begin
  AResult := Default(TChangeSetDecisionResult);
  Result := False;
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  LIngest := TAsWishCandidateIngest.Create(FSpecStore);
  try
    LCS := LIngest.LoadChangeSet(FProjectService.ProjectPath, AChangeSetId);
    if LCS.Id = '' then
    begin
      FStatus.LogError('AsWish.ChangeSet', 'ChangeSet not found: ' + AChangeSetId, '');
      Exit;
    end;

    // Record formal decision with status rejected (Canonical Spec trees remain untouched)
    LDecId := FDecisions.RecordChangeSetDecision(LCS, rsRejected, ARationale);

    FStatus.Info('AsWish.ChangeSet', Format('Rejected %s -> Decision %s recorded (Canonical Spec untouched)',
      [LCS.Id, LDecId]));
    AResult.Ok := True;
    AResult.ChangeSetId := LCS.Id;
    AResult.DecisionId := LDecId;
    Result := True;
  finally
    LIngest.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.ClarifyChangeSet(const AChangeSetId, AClarificationText: string): Boolean;
var
  LResult: TChangeSetDecisionResult;
begin
  Result := ClarifyChangeSet(AChangeSetId, AClarificationText, LResult);
end;

function TAsWishIntentChangeWorkflow.ClarifyChangeSet(const AChangeSetId, AClarificationText: string;
  out AResult: TChangeSetDecisionResult): Boolean;
var
  LIngest: TAsWishCandidateIngest;
  LCS: TChangeSet;
  LDecId: string;
begin
  AResult := Default(TChangeSetDecisionResult);
  Result := False;
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;

  LIngest := TAsWishCandidateIngest.Create(FSpecStore);
  try
    LCS := LIngest.LoadChangeSet(FProjectService.ProjectPath, AChangeSetId);
    if LCS.Id = '' then
    begin
      FStatus.LogError('AsWish.ChangeSet', 'ChangeSet not found: ' + AChangeSetId, '');
      Exit;
    end;

    // Record formal decision with status proposed/clarify (Canonical Spec trees remain untouched)
    LDecId := FDecisions.RecordChangeSetDecision(LCS, rsDeferred, AClarificationText);

    FStatus.Info('AsWish.ChangeSet', Format('Clarification requested for %s -> Decision %s recorded',
      [LCS.Id, LDecId]));
    AResult.Ok := True;
    AResult.ChangeSetId := LCS.Id;
    AResult.DecisionId := LDecId;
    Result := True;
  finally
    LIngest.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.ListCandidateIntents: TArray<TCandidateIntent>;
var
  LIngest: TAsWishCandidateIngest;
begin
  SetLength(Result, 0);
  if not FProjectService.IsOpen then Exit;

  LIngest := TAsWishCandidateIngest.Create(FSpecStore);
  try
    Result := LIngest.ListCandidateIntents(FProjectService.ProjectPath);
  finally
    LIngest.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.VerifyBaseline(const ABaselineId: string): Boolean;
begin
  Result := FSnapshot.VerifyBaseline(ABaselineId);
end;

function TAsWishIntentChangeWorkflow.ListBaselines: TArray<TAsWishBaseline>;
begin
  Result := FSnapshot.ListBaselines;
end;

function TAsWishIntentChangeWorkflow.ConfirmVisualBaselineFromDecision(const ADecisionId: string): string;
var
  LWorkflow: TAsWishVisualWorkflowService;
  LDifference: TAsWishDifferenceService;
begin
  Result := '';
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    Exit;
  end;
  LDifference := TAsWishDifferenceService.Create(FSpecStore, FSnapshot);
  try
    LWorkflow := TAsWishVisualWorkflowService.Create(FSpecStore, FSnapshot, FDecisions, LDifference);
    try
      Result := LWorkflow.ConfirmVisualBaseline(ADecisionId);
      TAsWishScanRenderWorkflow(FScan).RenderAll;
      FStatus.Info('AsWish.VisualBaseline', Format('Accepted Visual Baseline %s created (decision: %s)',
        [Result, ADecisionId]));
    finally
      LWorkflow.Free;
    end;
  finally
    LDifference.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.ConfirmVisualBaseline(const ARationale,
  ADefaultOriginNote: string; out AResult: TVisualConfirmResult): Boolean;
var
  LDecId: string;
  LViewIds: TList<string>;
begin
  AResult := Default(TVisualConfirmResult);
  if not FProjectService.IsOpen then
  begin
    FStatus.Warning('AsWish', 'No project open');
    AResult.Failure := 'no-project';
    Exit(False);
  end;

  if (FTreeBuilder.ViewNodes = nil) or (FTreeBuilder.ViewNodes.Count = 0) then
  begin
    FStatus.Warning('AsWish.VisualBaseline', 'No View Spec nodes to confirm');
    AResult.Failure := 'no-view-nodes';
    Exit(False);
  end;

  // If ARationale is already an existing decision ID, delegate directly
  if (ARationale <> '') and (FDecisions.FindById(ARationale).Id <> '') then
  begin
    AResult.DecisionId := ARationale;
    AResult.BaselineId := ConfirmVisualBaselineFromDecision(ARationale);
    AResult.Ok := AResult.BaselineId <> '';
    if not AResult.Ok then
      AResult.Failure := 'confirm-failed';
    Exit(AResult.Ok);
  end;

  // Collect affected view IDs and create formal decision
  LViewIds := TList<string>.Create;
  try
    for var LN in FTreeBuilder.ViewNodes do
      LViewIds.Add(LN.Id);

    var LRat := ARationale;
    if LRat = '' then
      LRat := ADefaultOriginNote;

    LDecId := FDecisions.AddDecision(dtConfirm,
      'Accepted Visual Baseline for View Spec',
      'Human confirmed current View Spec representation (wireframe-v1.0) as Accepted Visual Baseline.',
      LRat, LViewIds.ToArray);
    FDecisions.AcceptDecision(LDecId);
    FDecisions.Save;
  finally
    LViewIds.Free;
  end;

  AResult.DecisionId := LDecId;
  AResult.BaselineId := ConfirmVisualBaselineFromDecision(LDecId);
  AResult.Ok := AResult.BaselineId <> '';
  if not AResult.Ok then
    AResult.Failure := 'confirm-failed';
  Result := AResult.Ok;
end;

function TAsWishIntentChangeWorkflow.ConfirmVisualBaseline(const ARationale: string): string;
var
  LIgnored: TVisualConfirmResult;
begin
  ConfirmVisualBaseline(ARationale,
    'Visual preview confirmed via UI / Decision.', LIgnored);
  Result := LIgnored.BaselineId;
end;

function TAsWishIntentChangeWorkflow.CollectEvidence(const ABaselineId: string): TArray<TSpecEvidence>;
var
  LCollector: TAsWishEvidenceCollectorService;
  LDegraded: Integer;
begin
  if not FProjectService.IsOpen then
    raise Exception.Create('No project open');
  LDegraded := 0;
  LCollector := TAsWishEvidenceCollectorService.Create(FSpecStore, FSnapshot);
  try
    Result := LCollector.CollectImplementationEvidence(FProjectService.ProjectPath,
      ABaselineId, @LDegraded);
    FStatus.Info('AsWish.Evidence', Format('Collected %d evidence items for baseline %s (%d degraded refs)',
      [Length(Result), ABaselineId, LDegraded]));
  finally
    LCollector.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.ComputeDifference(const ABaselineId: string): TSpecDifferenceReport;
var
  LDifference: TAsWishDifferenceService;
  LWorkflow: TAsWishVisualWorkflowService;
  LEvidencePath: string;
begin
  if not FProjectService.IsOpen then
    raise Exception.Create('No project open');

  LEvidencePath := TPath.Combine(FProjectService.AsWishPath, 'evidence\implementation-evidence.yaml');
  if not TFile.Exists(LEvidencePath) then
    CollectEvidence(ABaselineId);

  LDifference := TAsWishDifferenceService.Create(FSpecStore, FSnapshot);
  try
    // Through the workflow, not the Difference service directly: the workflow
    // is what registers the VCL comparator and discovers the observation,
    // binding, constraint and style inputs. Calling the service directly -- as
    // this method used to -- left FComparators empty, so every view baseline
    // came back "Degraded: No platform visual comparator handled baseline" and
    // the L2/L3 visual comparison silently never ran in the desktop app. The
    // CLI had already gone through the workflow, so the two entry points were
    // answering different questions about the same repository.
    LWorkflow := TAsWishVisualWorkflowService.Create(FSpecStore, FSnapshot, FDecisions, LDifference);
    try
      Result := LWorkflow.ComputeDifference(FProjectService.ProjectPath, ABaselineId);
    finally
      LWorkflow.Free;
    end;
    FRender.RenderDifferencePage(Result, FProjectService.ProjectName);
    if Result.IsDegraded then
      FStatus.Info('AsWish.Difference', Format('Computed %d differences against baseline %s (Degraded: %s)',
        [Length(Result.Items), ABaselineId, Result.DegradedReason]))
    else
      FStatus.Info('AsWish.Difference', Format('Computed %d differences against baseline %s',
        [Length(Result.Items), ABaselineId]));
  finally
    LDifference.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.RecordDifferenceDecision(const ABaselineId, AAction,
  ARationale: string): string;
var
  LItemCount: Integer;
begin
  Result := RecordDifferenceDecision(ABaselineId, AAction, ARationale, LItemCount);
end;

function TAsWishIntentChangeWorkflow.RecordDifferenceDecision(const ABaselineId, AAction,
  ARationale: string; out AItemCount: Integer): string;
var
  LWorkflow: TAsWishVisualWorkflowService;
  LDifference: TAsWishDifferenceService;
  LReport: TSpecDifferenceReport;
  LJudgment: TDifferenceJudgment;
begin
  if not FProjectService.IsOpen then
    raise Exception.Create('No project open');
  LDifference := TAsWishDifferenceService.Create(FSpecStore, FSnapshot);
  try
    LWorkflow := TAsWishVisualWorkflowService.Create(FSpecStore, FSnapshot, FDecisions, LDifference);
    try
      LReport := ComputeDifference(ABaselineId);
      AItemCount := Length(LReport.Items);
      LJudgment := TSpecEnums.DifferenceJudgmentFromStr(AAction);
      Result := LWorkflow.RecordDifferenceDecision(LReport, LJudgment, ARationale);
      FRender.RenderDecisionsPage(ListDecisions, FProjectService.ProjectName);
      FStatus.Info('AsWish.Difference', Format('Recorded decision %s (%s) for baseline %s',
        [Result, AAction, ABaselineId]));
    finally
      LWorkflow.Free;
    end;
  finally
    LDifference.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.EvolveBaseline(const ABaselineId, ANote: string;
  out ANewBaseline: TAsWishBaseline): string;
var
  LDecId: string;
begin
  Result := EvolveBaseline(ABaselineId, ANote, ANewBaseline, LDecId);
end;

function TAsWishIntentChangeWorkflow.EvolveBaseline(const ABaselineId, ANote: string;
  out ANewBaseline: TAsWishBaseline; out ADecisionId: string): string;
var
  LWorkflow: TAsWishVisualWorkflowService;
  LDifference: TAsWishDifferenceService;
  LReport: TSpecDifferenceReport;
  LDecId: string;
  I: Integer;
  LExistingDec: TSpecDecision;
begin
  ANewBaseline := Default(TAsWishBaseline);
  ADecisionId := '';
  if not FProjectService.IsOpen then
    raise Exception.Create('No project open');

  // Fail-closed defense: if the latest difference decision on this baseline was rejected by human,
  // evolution is strictly blocked until human accepts or revision is verified.
  if FDecisions <> nil then
  begin
    for I := FDecisions.Decisions.Count - 1 downto 0 do
    begin
      LExistingDec := FDecisions.Decisions[I];
      if (Pos(ABaselineId, LExistingDec.Title) > 0) or
         (Pos(ABaselineId, LExistingDec.DecisionText) > 0) or
         (LExistingDec.ChangeSetId = 'cs-evolve-' + ABaselineId) then
      begin
        if LExistingDec.Status = dsRejected then
          raise Exception.CreateFmt('Cannot evolve baseline "%s": latest difference decision "%s" was rejected by human (%s)',
            [ABaselineId, LExistingDec.Id, LExistingDec.Rationale]);
        Break;
      end;
    end;
  end;

  LDifference := TAsWishDifferenceService.Create(FSpecStore, FSnapshot);
  try
    LWorkflow := TAsWishVisualWorkflowService.Create(FSpecStore, FSnapshot, FDecisions, LDifference);
    try
      LReport := ComputeDifference(ABaselineId);
      LDecId := LWorkflow.RecordDifferenceDecision(LReport, djAcceptable, ANote, 'cs-evolve-' + ABaselineId);
      Result := LWorkflow.EvolveBaseline(ABaselineId, LDecId, ANewBaseline);
      TAsWishScanRenderWorkflow(FScan).RenderAll;
      FRender.RenderDecisionsPage(ListDecisions, FProjectService.ProjectName);
      ADecisionId := LDecId;
      FStatus.Info('AsWish.Evolve', Format('Evolved new Accepted Baseline %s (snapshot: %s, parent: %s)',
        [Result, ANewBaseline.SnapshotName, ABaselineId]));
    finally
      LWorkflow.Free;
    end;
  finally
    LDifference.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.ExportAgentHandoff(const ABaselineId: string): string;
var
  LWorkflow: TAsWishVisualWorkflowService;
  LDifference: TAsWishDifferenceService;
begin
  Result := '';
  if not FProjectService.IsOpen then
    raise Exception.Create('No project open');
  LDifference := TAsWishDifferenceService.Create(FSpecStore, FSnapshot);
  try
    LWorkflow := TAsWishVisualWorkflowService.Create(FSpecStore, FSnapshot, FDecisions, LDifference);
    try
      Result := LWorkflow.ExportAgentHandoff(FProjectService.ProjectPath, ABaselineId);
      FStatus.Info('AsWish.Handoff', 'Exported agent handoff package to ' + Result);
    finally
      LWorkflow.Free;
    end;
  finally
    LDifference.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.ExportRevisionHandoff(const ABaselineId, ADecisionId: string): string;
var
  LWorkflow: TAsWishVisualWorkflowService;
  LDifference: TAsWishDifferenceService;
begin
  Result := '';
  if not FProjectService.IsOpen then
    raise Exception.Create('No project open');
  LDifference := TAsWishDifferenceService.Create(FSpecStore, FSnapshot);
  try
    LWorkflow := TAsWishVisualWorkflowService.Create(FSpecStore, FSnapshot, FDecisions, LDifference);
    try
      Result := LWorkflow.ExportRevisionHandoff(FProjectService.ProjectPath, ABaselineId, ADecisionId);
      FStatus.Info('AsWish.Revision', 'Exported revision handoff package to ' + Result);
    finally
      LWorkflow.Free;
    end;
  finally
    LDifference.Free;
  end;
end;

function TAsWishIntentChangeWorkflow.ListDecisions: TArray<TSpecDecision>;
begin
  if not FProjectService.IsOpen then
  begin
    SetLength(Result, 0);
    Exit;
  end;
  FDecisions.Initialize(FProjectService.AsWishPath);
  FDecisions.Load;
  Result := FDecisions.Decisions.ToArray;
end;

end.
