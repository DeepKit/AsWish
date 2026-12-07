{******************************************************************************
  AsWish.MainForm.Inspector
  WO-20261207-0110 P2: Inspector sidebar extracted from MainForm.
******************************************************************************}
unit AsWish.MainForm.Inspector;

interface

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Buttons,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  AsWish.MainForm;

type
  TMainFormInspectorCrack = class(TAsWishMainForm);

procedure BuildInspectorPanelUI(AForm: TAsWishMainForm);
procedure DoInspectorCloseClick(AForm: TAsWishMainForm; Sender: TObject);
procedure DoInspectorSubmitClick(AForm: TAsWishMainForm; Sender: TObject);
procedure DoInspectorIntentKeyDown(AForm: TAsWishMainForm; Sender: TObject; var Key: Word; Shift: TShiftState);
function SubmitInspectorIntent(AForm: TAsWishMainForm): string;
function PerformInspectorSubmit(AForm: TAsWishMainForm; const ANodeId, AText: string): string;

implementation

uses
  System.IOUtils,
  AsWish.UI.Types,
  AsWish.Models,
  AsWish.Binding.HB;

procedure BuildInspectorPanelUI(AForm: TAsWishMainForm);
var
  LBottomPanel, LInputRow: TPanel;
  F: TMainFormInspectorCrack;
begin
  F := TMainFormInspectorCrack(AForm);
  if F.RightPanel = nil then Exit;
  F.RightPanel.Width := 280;

  F.FInspectorTopBar := TPanel.Create(AForm);
  F.FInspectorTopBar.Parent := F.RightPanel;
  F.FInspectorTopBar.Align := alTop;
  F.FInspectorTopBar.Height := 28;
  F.FInspectorTopBar.BevelOuter := bvNone;

  F.FInspectorTitleLabel := TLabel.Create(F.FInspectorTopBar);
  F.FInspectorTitleLabel.Parent := F.FInspectorTopBar;
  F.FInspectorTitleLabel.Align := alLeft;
  F.FInspectorTitleLabel.Caption := ' 节点速览 (Inspector)';
  F.FInspectorTitleLabel.Font.Style := [fsBold];
  F.FInspectorTitleLabel.Layout := tlCenter;

  F.FInspectorCloseBtn := TSpeedButton.Create(F.FInspectorTopBar);
  F.FInspectorCloseBtn.Parent := F.FInspectorTopBar;
  F.FInspectorCloseBtn.Align := alRight;
  F.FInspectorCloseBtn.Width := 24;
  F.FInspectorCloseBtn.Caption := '×';
  F.FInspectorCloseBtn.Flat := True;
  F.FInspectorCloseBtn.OnClick := F.DoInspectorCloseClick;

  F.FInspectorNodeLabel := TLabel.Create(F.RightPanel);
  F.FInspectorNodeLabel.Parent := F.RightPanel;
  F.FInspectorNodeLabel.Align := alTop;
  F.FInspectorNodeLabel.Height := 24;
  F.FInspectorNodeLabel.Font.Style := [fsBold];
  F.FInspectorNodeLabel.Caption := ' [未选择节点]';
  F.FInspectorNodeLabel.Layout := tlCenter;

  LBottomPanel := TPanel.Create(AForm);
  LBottomPanel.Parent := F.RightPanel;
  LBottomPanel.Align := alBottom;
  LBottomPanel.Height := 76;
  LBottomPanel.BevelOuter := bvNone;

  F.FInspectorIntentPrompt := TLabel.Create(LBottomPanel);
  F.FInspectorIntentPrompt.Parent := LBottomPanel;
  F.FInspectorIntentPrompt.Align := alTop;
  F.FInspectorIntentPrompt.Height := 22;
  F.FInspectorIntentPrompt.Caption := ' 快速修订意图 (Enter 提交):';
  F.FInspectorIntentPrompt.Layout := tlCenter;

  LInputRow := TPanel.Create(LBottomPanel);
  LInputRow.Parent := LBottomPanel;
  LInputRow.Align := alClient;
  LInputRow.BevelOuter := bvNone;

  F.FInspectorSubmitBtn := TSpeedButton.Create(LInputRow);
  F.FInspectorSubmitBtn.Parent := LInputRow;
  F.FInspectorSubmitBtn.Align := alRight;
  F.FInspectorSubmitBtn.Width := 50;
  F.FInspectorSubmitBtn.Caption := '提交';
  F.FInspectorSubmitBtn.OnClick := F.DoInspectorSubmitClick;

  F.FInspectorIntentEdit := TEdit.Create(LInputRow);
  F.FInspectorIntentEdit.Parent := LInputRow;
  F.FInspectorIntentEdit.Align := alClient;
  F.FInspectorIntentEdit.OnKeyDown := F.DoInspectorIntentKeyDown;

  F.FInspectorPropsMemo := TMemo.Create(F.RightPanel);
  F.FInspectorPropsMemo.Parent := F.RightPanel;
  F.FInspectorPropsMemo.Align := alClient;
  F.FInspectorPropsMemo.ReadOnly := True;
  F.FInspectorPropsMemo.ScrollBars := ssVertical;
end;

procedure DoInspectorCloseClick(AForm: TAsWishMainForm; Sender: TObject);
var
  F: TMainFormInspectorCrack;
begin
  F := TMainFormInspectorCrack(AForm);
  if F.RightPanel <> nil then
    F.RightPanel.Visible := False;
  if F.RightSplitter <> nil then
    F.RightSplitter.Visible := False;
end;

procedure DoInspectorSubmitClick(AForm: TAsWishMainForm; Sender: TObject);
begin
  SubmitInspectorIntent(AForm);
end;

procedure DoInspectorIntentKeyDown(AForm: TAsWishMainForm; Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    SubmitInspectorIntent(AForm);
    Key := 0;
  end;
end;

function SubmitInspectorIntent(AForm: TAsWishMainForm): string;
var
  LNodeId, LText: string;
  F: TMainFormInspectorCrack;
begin
  F := TMainFormInspectorCrack(AForm);
  Result := '';
  if F.FController = nil then Exit;
  LNodeId := Trim(F.FCurrentInspectedNodeId);
  LText := Trim(F.FInspectorIntentEdit.Text);
  Result := PerformInspectorSubmit(AForm, LNodeId, LText);
  if Result <> '' then
    F.FInspectorIntentEdit.Text := '';
end;

function PerformInspectorSubmit(AForm: TAsWishMainForm; const ANodeId, AText: string): string;
var
  LTree: TTreeType;
  F: TMainFormInspectorCrack;
begin
  F := TMainFormInspectorCrack(AForm);
  Result := '';
  if F.FController = nil then Exit;
  if (ANodeId = '') or (AText = '') then Exit;

  // WO-0057 1.2: Unify Inspector submission with HB Deck entry point.
  // We route Inspector submission through FHBBinding.SubmitInspectorIntent (which calls
  // ProcessHbAction with cisGUI and ANodeId as ContextId) because:
  // 1. ProcessHbAction is the single source of truth (SSOT) for all human intent submissions across
  //    both keyboard deck (cisKeyboard) and sidebar GUI (cisGUI), keeping EHAI audit traces and
  //    LastChangeSetId state synchronized.
  // 2. It ensures Inspector-submitted ChangeSets immediately populate FHBBinding.LastChangeSetId,
  //    making them targetable by subsequent deck actions (e.g. Enter to commit, Esc to reject).
  // 3. THbChoiceAction natively models cisGUI as input source and ContextId as target node ref.
  if F.FHBBinding <> nil then
    Result := F.FHBBinding.SubmitInspectorIntent(ANodeId, AText)
  else
  begin
    LTree := TSpecEnums.TreeFromNodePrefix(ANodeId);
    Result := F.FController.SubmitUserIntent(ANodeId, LTree, AText);
  end;

  F.UpdateHbDeckStatus(Format('[Inspector] ChangeSet %s submitted for %s', [Result, ANodeId]));
  F.UpdateGhosts(AText, [ANodeId]);
end;

end.
