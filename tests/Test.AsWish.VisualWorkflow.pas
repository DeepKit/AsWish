{ ============================================================================
  Test.AsWish.VisualWorkflow.pas
  WO-0032: Automated Tests for Visual Workflow Application Service (ADR-2).
  Covers AC1 (Headless), AC2 (Shared API), AC3 (Human Auth), AC4 (Traceability),
  and AC5 (4-Exit Difference Judgment).
  ============================================================================ }
unit Test.AsWish.VisualWorkflow;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, System.IOUtils,
  System.Generics.Collections, AsWish.Models, AsWish.Hash,
  AsWish.Services.SpecStore, AsWish.Services.Snapshot, AsWish.Services.Decisions,
  AsWish.Services.Difference, AsWish.Services.VisualWorkflow,
  AsWish.Plugins.VCL.Difference,
  Test.AsWish.FixtureHelper;

type
  [TestFixture]
  TTestAsWishVisualWorkflow = class
  private
    FTestDir: string;
    FStore: TAsWishStoreService;
    FSnapshot: TAsWishSnapshotService;
    FDecisions: TAsWishDecisionsService;
    FDifference: TAsWishDifferenceService;
    FWorkflow: TAsWishVisualWorkflowService;
    function MakeViewNode(const AId, ATitle, AKind, AParentId: string): TSpecNode;
    function CreateSampleViewTree: TList<TSpecNode>;
  public
    [Setup] procedure SetUp;
    [TearDown] procedure TearDown;
    [Test] procedure Test01_ZeroUiDependency_HeadlessExecution;
    [Test] procedure Test02_ConfirmVisualBaseline_ValidatesHumanDecision;
    [Test] procedure Test03_ConfirmVisualBaseline_Success_LinksDecisionAndSnapshot;
    [Test] procedure Test04_RecordDifferenceDecision_FourExits;
    [Test] procedure Test05_ExportAgentHandoff_ContainsScopeBoundaries;
    [Test] procedure Test06_ExportRevisionHandoff_GeneratesCorrectPackage;
    [Test] procedure Test07_EvolveBaseline_RefusesUnacceptedDecision_FailClosed;
    [Test] procedure Test08_ExportRevisionHandoff_RefusesNonRejectedDecision;
    [Test] procedure Test09_ComputeDifference_Twice_DoesNotDoubleItems;
  end;

implementation

function TTestAsWishVisualWorkflow.MakeViewNode(const AId, ATitle, AKind, AParentId: string): TSpecNode;
begin
  Result := Default(TSpecNode);
  Result.Id := AId;
  Result.Title := ATitle;
  Result.Kind := AKind;
  Result.ParentId := AParentId;
  Result.Status := nsConfirmed;
  Result.Confidence := clHigh;
  Result.SourceLayer := slHumanDecision;
  Result.ContentHash := TSpecHash.NodeContentHash(Result);
  Result.RelationHash := TSpecHash.NodeRelationHash(Result);
end;

function TTestAsWishVisualWorkflow.CreateSampleViewTree: TList<TSpecNode>;
begin
  Result := TList<TSpecNode>.Create;
  Result.Add(MakeViewNode('view-main', 'Main Form', 'page', ''));
  Result.Add(MakeViewNode('view-btn-ok', 'OK Button', 'component', 'view-main'));
end;

procedure TTestAsWishVisualWorkflow.SetUp;
begin
  FTestDir := TPath.Combine(TPath.GetTempPath, 'aswish-wf-test-' + TGuid.NewGuid.ToString.Substring(1, 8));
  TDirectory.CreateDirectory(FTestDir);
  FStore := TAsWishStoreService.Create;
  FStore.Initialize(FTestDir);
  FStore.CreateDirectoryStructure;
  FSnapshot := TAsWishSnapshotService.Create(FStore);
  FDecisions := TAsWishDecisionsService.Create;
  FDecisions.Initialize(TPath.Combine(FTestDir, '.AsWish'));
  FDecisions.Load;
  FDifference := TAsWishDifferenceService.Create(FStore, FSnapshot);
  FWorkflow := TAsWishVisualWorkflowService.Create(FStore, FSnapshot, FDecisions, FDifference);
end;

procedure TTestAsWishVisualWorkflow.TearDown;
begin
  FWorkflow.Free;
  FDifference.Free;
  FDecisions.Free;
  FSnapshot.Free;
  FStore.Free;
  if TDirectory.Exists(FTestDir) then
    TDirectory.Delete(FTestDir, True);
end;

procedure TTestAsWishVisualWorkflow.Test01_ZeroUiDependency_HeadlessExecution;
begin
  // AC1 & AC2: Zero UI / IShell dependency, runs completely headless
  Assert.IsNotNull(FWorkflow, 'Workflow service must construct cleanly without UI/Shell dependencies');
end;

procedure TTestAsWishVisualWorkflow.Test02_ConfirmVisualBaseline_ValidatesHumanDecision;
var
  LNodes: TList<TSpecNode>;
  LDecId: string;
begin
  // AC3: Validates decision existence and human acceptance
  LNodes := CreateSampleViewTree;
  try
    FStore.WriteTreeFile('trees/view-tree.yaml', ttView, LNodes);
  finally
    LNodes.Free;
  end;

  // 1. Empty decision ID
  Assert.WillRaise(procedure begin FWorkflow.ConfirmVisualBaseline(''); end,
    Exception, 'Empty DecisionId must be rejected');

  // 2. Non-existent decision ID
  Assert.WillRaise(procedure begin FWorkflow.ConfirmVisualBaseline('dec-nonexistent-0001'); end,
    Exception, 'Non-existent DecisionId must be rejected');

  // 3. Proposed (not accepted) decision
  LDecId := FDecisions.AddDecision(dtConfirm, 'Proposed confirm', 'Pending review', '', ['view-main']);
  FDecisions.Save;
  Assert.WillRaise(procedure begin FWorkflow.ConfirmVisualBaseline(LDecId); end,
    Exception, 'Unaccepted decision must be rejected');
end;

procedure TTestAsWishVisualWorkflow.Test03_ConfirmVisualBaseline_Success_LinksDecisionAndSnapshot;
var
  LNodes: TList<TSpecNode>;
  LDecId, LBaseId: string;
  LBaseline: TAsWishBaseline;
begin
  // AC3 & AC4: Observable and Decision strong bidirectional trace
  LNodes := CreateSampleViewTree;
  try
    FStore.WriteTreeFile('trees/view-tree.yaml', ttView, LNodes);
  finally
    LNodes.Free;
  end;

  LDecId := FDecisions.AddDecision(dtConfirm, 'Confirm Visual Baseline',
    'Human accepts visual baseline', 'Accepted wireframe layout.', ['view-main', 'view-btn-ok']);
  FDecisions.AcceptDecision(LDecId);
  FDecisions.Save;

  LBaseId := FWorkflow.ConfirmVisualBaseline(LDecId, 'wireframe-v1.0', 'html/visual-preview.html');
  Assert.IsTrue(LBaseId.StartsWith('B-'), 'Baseline ID should start with B-');

  Assert.IsTrue(FSnapshot.LoadBaseline(LBaseId, LBaseline), 'Created baseline must be loadable');
  Assert.AreEqual(LDecId, LBaseline.DecisionId, 'Baseline must record the authoritative DecisionId');
  Assert.AreEqual('wireframe-v1.0', LBaseline.RendererVersion, 'Baseline must record renderer version');
  Assert.AreEqual('html/visual-preview.html', LBaseline.VisualBinding, 'Baseline must record visual binding');
end;

procedure TTestAsWishVisualWorkflow.Test04_RecordDifferenceDecision_FourExits;
var
  LReport: TSpecDifferenceReport;
  LItem: TSpecDifferenceItem;
  LDecId: string;
  LDec: TSpecDecision;
begin
  // AC4 & AC5: 4-exit difference judgment mapped to existing decisions
  LReport := Default(TSpecDifferenceReport);
  LReport.BaselineId := 'B-0001';
  LReport.TreeType := 'view';
  SetLength(LReport.Items, 1);
  LItem := Default(TSpecDifferenceItem);
  LItem.NodeId := 'view-btn-ok';
  LItem.Kind := dkChanged;
  LItem.ChangedAspect := daRelation;
  LItem.BaselineHash := 'base-hash-123';
  LItem.EvidenceHash := 'evid-hash-456';
  LItem.Note := 'parent relation mismatch';
  LReport.Items[0] := LItem;

  // Exit 1: djNoImportantDifference -> accepted
  LDecId := FWorkflow.RecordDifferenceDecision(LReport, djNoImportantDifference, 'Trivial layout delta');
  LDec := FDecisions.FindById(LDecId);
  Assert.AreEqual(Integer(dsAccepted), Integer(LDec.Status), 'djNoImportantDifference must be accepted');

  // Exit 2: djAcceptable -> accepted
  LDecId := FWorkflow.RecordDifferenceDecision(LReport, djAcceptable, 'Accept deliberate layout change');
  LDec := FDecisions.FindById(LDecId);
  Assert.AreEqual(Integer(dsAccepted), Integer(LDec.Status), 'djAcceptable must be accepted');

  // Exit 3: djUnacceptable -> rejected
  LDecId := FWorkflow.RecordDifferenceDecision(LReport, djUnacceptable, 'Button parent violates layout spec');
  LDec := FDecisions.FindById(LDecId);
  Assert.AreEqual(Integer(dsRejected), Integer(LDec.Status), 'djUnacceptable must be rejected');

  // Exit 4: djUnresolved -> proposed
  LDecId := FWorkflow.RecordDifferenceDecision(LReport, djUnresolved, 'Needs review with design team');
  LDec := FDecisions.FindById(LDecId);
  Assert.AreEqual(Integer(dsProposed), Integer(LDec.Status), 'djUnresolved must be proposed');
end;

procedure TTestAsWishVisualWorkflow.Test05_ExportAgentHandoff_ContainsScopeBoundaries;
var
  LNodes: TList<TSpecNode>;
  LDecId, LBaseId, LHandoffFile, LText: string;
begin
  LNodes := CreateSampleViewTree;
  try
    FStore.WriteTreeFile('trees/view-tree.yaml', ttView, LNodes);
  finally
    LNodes.Free;
  end;
  LDecId := FDecisions.AddDecision(dtConfirm, 'Confirm Visual Design', 'Approve wireframe', 'Intent aligned', ['view-main']);
  FDecisions.AcceptDecision(LDecId);
  LBaseId := FWorkflow.ConfirmVisualBaseline(LDecId);

  LHandoffFile := FWorkflow.ExportAgentHandoff(FTestDir, LBaseId);
  Assert.IsTrue(TFile.Exists(LHandoffFile), 'agent-handoff.md must exist');
  LText := TFile.ReadAllText(LHandoffFile, TEncoding.UTF8);
  Assert.IsTrue(Pos('## 5. Execution Scope & Boundaries', LText) > 0, 'Must contain scope boundaries');
  Assert.IsTrue(Pos('Target Project Root:', LText) > 0, 'Must declare target project root');
  Assert.IsTrue(Pos('Allowed Modified Files:', LText) > 0, 'Must declare allowed files');
  Assert.IsTrue(Pos('Strictly Forbidden Paths:', LText) > 0, 'Must declare forbidden paths');
end;

procedure TTestAsWishVisualWorkflow.Test06_ExportRevisionHandoff_GeneratesCorrectPackage;
var
  LNodes: TList<TSpecNode>;
  LDecId, LBaseId, LRejectDecId, LRevisionFile, LText: string;
  LReport: TSpecDifferenceReport;
  LItem: TSpecDifferenceItem;
begin
  LNodes := CreateSampleViewTree;
  try
    FStore.WriteTreeFile('trees/view-tree.yaml', ttView, LNodes);
  finally
    LNodes.Free;
  end;
  LDecId := FDecisions.AddDecision(dtConfirm, 'Confirm Visual Design', 'Approve wireframe', 'Intent aligned', ['view-main']);
  FDecisions.AcceptDecision(LDecId);
  LBaseId := FWorkflow.ConfirmVisualBaseline(LDecId);

  // Record unacceptable difference
  LReport := Default(TSpecDifferenceReport);
  LReport.BaselineId := LBaseId;
  LReport.TreeType := 'view';
  SetLength(LReport.Items, 1);
  LItem := Default(TSpecDifferenceItem);
  LItem.NodeId := 'view-btn-ok';
  LItem.Kind := dkChanged;
  LItem.ChangedAspect := daRelation;
  LItem.Note := 'L2 Layout Difference: Expected Cancel left-of Confirm';
  LReport.Items[0] := LItem;
  FDifference.WriteDifferenceFile('difference.yaml', LReport);

  LRejectDecId := FWorkflow.RecordDifferenceDecision(LReport, djUnacceptable, 'Cancel button must be left-of Confirm');
  LRevisionFile := FWorkflow.ExportRevisionHandoff(FTestDir, LBaseId, LRejectDecId);

  Assert.IsTrue(TFile.Exists(LRevisionFile), 'revision-handoff file must exist');
  LText := TFile.ReadAllText(LRevisionFile, TEncoding.UTF8);
  Assert.IsTrue(Pos('# Agent Revision & Correction Package', LText) > 0);
  Assert.IsTrue(Pos(LBaseId, LText) > 0);
  Assert.IsTrue(Pos(LRejectDecId, LText) > 0);
  Assert.IsTrue(Pos('Cancel button must be left-of Confirm', LText) > 0);
  Assert.IsTrue(Pos('L2 Layout Difference', LText) > 0);
  Assert.IsTrue(Pos('## 4. Execution Scope & Boundaries', LText) > 0);
end;

procedure TTestAsWishVisualWorkflow.Test07_EvolveBaseline_RefusesUnacceptedDecision_FailClosed;
var
  LNodes: TList<TSpecNode>;
  LDecId, LBaseId, LRejectDecId: string;
  LReport: TSpecDifferenceReport;
  LNewBaseline: TAsWishBaseline;
  LExceptThrown: Boolean;
begin
  LNodes := CreateSampleViewTree;
  try
    FStore.WriteTreeFile('trees/view-tree.yaml', ttView, LNodes);
  finally
    LNodes.Free;
  end;
  LDecId := FDecisions.AddDecision(dtConfirm, 'Confirm Visual Design', 'Approve wireframe', 'Intent aligned', ['view-main']);
  FDecisions.AcceptDecision(LDecId);
  LBaseId := FWorkflow.ConfirmVisualBaseline(LDecId);

  LReport := Default(TSpecDifferenceReport);
  LReport.BaselineId := LBaseId;
  LReport.TreeType := 'view';
  LRejectDecId := FWorkflow.RecordDifferenceDecision(LReport, djUnacceptable, 'Rejected layout deviation');

  LExceptThrown := False;
  try
    FWorkflow.EvolveBaseline(LBaseId, LRejectDecId, LNewBaseline);
  except
    on E: Exception do
    begin
      LExceptThrown := True;
      Assert.IsTrue(Pos('must be accepted to evolve baseline', E.Message) > 0,
        'Exception must state decision must be accepted');
    end;
  end;
  Assert.IsTrue(LExceptThrown, 'EvolveBaseline must fail-closed on rejected decision');
end;

procedure TTestAsWishVisualWorkflow.Test08_ExportRevisionHandoff_RefusesNonRejectedDecision;
var
  LNodes: TList<TSpecNode>;
  LDecId, LBaseId: string;
  LExceptThrown: Boolean;
begin
  LNodes := CreateSampleViewTree;
  try
    FStore.WriteTreeFile('trees/view-tree.yaml', ttView, LNodes);
  finally
    LNodes.Free;
  end;
  LDecId := FDecisions.AddDecision(dtConfirm, 'Confirm Visual Design', 'Approve wireframe', 'Intent aligned', ['view-main']);
  FDecisions.AcceptDecision(LDecId);
  LBaseId := FWorkflow.ConfirmVisualBaseline(LDecId);

  LExceptThrown := False;
  try
    FWorkflow.ExportRevisionHandoff(FTestDir, LBaseId, LDecId);
  except
    on E: Exception do
      LExceptThrown := True;
  end;
  Assert.IsTrue(LExceptThrown, 'ExportRevisionHandoff must throw exception when decision is not rejected');
end;

procedure TTestAsWishVisualWorkflow.Test09_ComputeDifference_Twice_DoesNotDoubleItems;
var
  LNodes: TList<TSpecNode>;
  LDecId, LBaseId, LAsWishDir: string;
  LReport1, LReport2: TSpecDifferenceReport;
  LCount1, LCount2: Integer;
  LSrcDir, LSrcPath: string;
  LEvList: TList<TSpecEvidence>;
  LEv: TSpecEvidence;
begin
  // Minimal VCL L2/L3 fixture (same shape as Provenance.Diff) so Items > 0.
  LAsWishDir := TPath.Combine(FTestDir, '.AsWish');
  LNodes := TList<TSpecNode>.Create;
  try
    LNodes.Add(MakeViewNode('node_view_root', 'Main Form', 'page', ''));
    LNodes.Add(MakeViewNode('node_btn_cancel', 'Cancel', 'component', 'node_view_root'));
    LNodes.Add(MakeViewNode('node_btn_confirm', 'Confirm', 'component', 'node_view_root'));
    FStore.WriteTreeFile('trees/view-tree.yaml', ttView, LNodes);
  finally
    LNodes.Free;
  end;

  WriteFixtureText(TPath.Combine(LAsWishDir, 'layout-constraints.json'),
    '{' + sLineBreak +
    '  "node_btn_cancel": {' + sLineBreak +
    '    "relation": "left-of node_btn_confirm",' + sLineBreak +
    '    "provenance": {"decision_id": "dec-0001", "statement": "Cancel left-of Confirm"}' + sLineBreak +
    '  }' + sLineBreak +
    '}', TEncoding.UTF8);
  WriteFixtureText(TPath.Combine(LAsWishDir, 'visual-binding.yaml'),
    'identity_map:' + sLineBreak +
    '  AW_BtnConfirm: node_btn_confirm' + sLineBreak +
    '  AW_BtnCancel: node_btn_cancel' + sLineBreak, TEncoding.UTF8);

  LDecId := FDecisions.AddDecision(dtConfirm, 'Init Baseline', 'Init', 'Approved',
    ['node_btn_cancel', 'node_btn_confirm']);
  FDecisions.AcceptDecision(LDecId);
  FDecisions.Save;
  LBaseId := FWorkflow.ConfirmVisualBaseline(LDecId);

  LSrcDir := TPath.Combine(FTestDir, 'src');
  TDirectory.CreateDirectory(LSrcDir);
  LSrcPath := TPath.Combine(LSrcDir, 'MainForm.pas');
  WriteFixtureText(LSrcPath, 'unit MainForm;'#13#10, TEncoding.UTF8);
  LEvList := TList<TSpecEvidence>.Create;
  try
    LEv := Default(TSpecEvidence);
    LEv.Id := 'ev-impl-0001';
    LEv.SourceLayer := slImplementation;
    LEv.Path := 'src/MainForm.pas';
    LEv.Excerpt := 'unit MainForm;';
    LEv.Confidence := clHigh;
    LEv.CreatedAt := Now;
    LEv.UpdatedAt := Now;
    LEv.SourceFileHash := TSpecHash.FileSha256Hex(LSrcPath);
    LEv.ContentHash := TSpecHash.Sha256Hex(LEv.Excerpt);
    SetLength(LEv.ReferencedBy, 1);
    LEv.ReferencedBy[0] := 'node_btn_confirm';
    LEvList.Add(LEv);
    FStore.WriteEvidenceFile('evidence/implementation-evidence.yaml', LEvList);
  finally
    LEvList.Free;
  end;

  // Inverted layout observation -> at least one relation difference.
  WriteFixtureText(TPath.Combine(LAsWishDir, 'runtime-observation.json'),
    '{"Platform": "VCL", "Observations": [' + sLineBreak +
    '  {"Name": "AW_BtnConfirm", "Bounds": {"Left": 180, "Top": 160, "Width": 80, "Height": 30}},' + sLineBreak +
    '  {"Name": "AW_BtnCancel", "Bounds": {"Left": 276, "Top": 160, "Width": 80, "Height": 30}}]}',
    TEncoding.UTF8);

  LReport1 := FWorkflow.ComputeDifference(FTestDir, LBaseId);
  LCount1 := Length(LReport1.Items);
  Assert.IsTrue(LCount1 > 0,
    'Test09 must exercise a real non-empty difference (not 0==0 green)');

  LReport2 := FWorkflow.ComputeDifference(FTestDir, LBaseId);
  LCount2 := Length(LReport2.Items);
  Assert.AreEqual<Integer>(LCount1, LCount2,
    'Second ComputeDifference must not double L2/L3 items via duplicate comparator registration');

  // Counterfactual: RegisterComparator again must still not double (platform dedupe).
  FDifference.RegisterComparator(TAsWishVCLDifferenceComparator.Create);
  LReport2 := FWorkflow.ComputeDifference(FTestDir, LBaseId);
  Assert.AreEqual<Integer>(LCount1, Length(LReport2.Items),
    'Manual re-register of same platform comparator must not multiply items');
end;

initialization
  TDUnitX.RegisterTestFixture(TTestAsWishVisualWorkflow);

end.