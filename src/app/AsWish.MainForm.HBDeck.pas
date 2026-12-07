{******************************************************************************
  AsWish.MainForm.HBDeck
  WO-20261207-0110 P2: HB 0-9 choice deck extracted from MainForm.
******************************************************************************}
unit AsWish.MainForm.HBDeck;

interface

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Buttons,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.Graphics,
  AsWish.MainForm;

type
  TMainFormHBCrack = class(TAsWishMainForm);

procedure BuildHBDeckUI(AForm: TAsWishMainForm);
procedure DoHbButtonClick(AForm: TAsWishMainForm; Sender: TObject);
procedure DoFormKeyDown(AForm: TAsWishMainForm; Sender: TObject; var Key: Word; Shift: TShiftState);
procedure TriggerHbCandidate(AForm: TAsWishMainForm; AIndex: Integer);
procedure TriggerHbRegenerate(AForm: TAsWishMainForm);
procedure TriggerHbOverride(AForm: TAsWishMainForm);
procedure TriggerHbBack(AForm: TAsWishMainForm);
procedure TriggerHbCommit(AForm: TAsWishMainForm);
procedure TriggerHbReject(AForm: TAsWishMainForm);
procedure TriggerHbExtractLesson(AForm: TAsWishMainForm);
procedure SetHbExtractControlsVisible(AForm: TAsWishMainForm; const AVisible: Boolean);
function GetHBShareConsent(AForm: TAsWishMainForm): Boolean;
procedure TriggerExtractLesson(AForm: TAsWishMainForm);
procedure UpdateHbDeckStatus(AForm: TAsWishMainForm; const AMsg: string);

implementation

uses
  System.IOUtils,
  Vcl.Dialogs,
  Vcl.Edge,
  DeepBase.EHAI.Types,
  DeepBase.HB.Choice.Types,
  AsWish.UI.Types,
  AsWish.Models,
  AsWish.Binding.HB;

procedure BuildHBDeckUI(AForm: TAsWishMainForm);
var
  I: Integer;
  LBtn: TSpeedButton;
  LBtnCaptions: array[0..9] of string;
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.BottomPanel = nil then Exit;

  LBtnCaptions[1] := '1: Rev 1';
  LBtnCaptions[2] := '2: Rev 2';
  LBtnCaptions[3] := '3: Rev 3';
  LBtnCaptions[4] := '4: Rev 4';
  LBtnCaptions[5] := '5: Rev 5';
  LBtnCaptions[6] := '6: Rev 6';
  LBtnCaptions[7] := '7: Rev 7';
  LBtnCaptions[8] := '8: Regen';
  LBtnCaptions[9] := '9: Override';
  LBtnCaptions[0] := '0: Back';

  F.FHBDeckPanel := TPanel.Create(AForm);
  F.FHBDeckPanel.Parent := F.BottomPanel;
  F.FHBDeckPanel.Align := alTop;
  F.FHBDeckPanel.Height := 28;
  F.FHBDeckPanel.BevelOuter := bvNone;
  F.FHBDeckPanel.Color := clBtnFace;

  for I := 1 to 7 do
  begin
    LBtn := TSpeedButton.Create(F.FHBDeckPanel);
    LBtn.Parent := F.FHBDeckPanel;
    LBtn.Align := alLeft;
    LBtn.Width := 58;
    LBtn.Tag := I;
    LBtn.Caption := LBtnCaptions[I];
    // Method (Sender) — not the free procedure (AForm, Sender).
    LBtn.OnClick := F.DoHbButtonClick;
    F.FHBDeckButtons[I] := LBtn;
  end;

  for I := 8 to 9 do
  begin
    LBtn := TSpeedButton.Create(F.FHBDeckPanel);
    LBtn.Parent := F.FHBDeckPanel;
    LBtn.Align := alLeft;
    LBtn.Width := 68;
    LBtn.Tag := I;
    LBtn.Caption := LBtnCaptions[I];
    LBtn.OnClick := F.DoHbButtonClick;
    F.FHBDeckButtons[I] := LBtn;
  end;

  LBtn := TSpeedButton.Create(F.FHBDeckPanel);
  LBtn.Parent := F.FHBDeckPanel;
  LBtn.Align := alLeft;
  LBtn.Width := 55;
  LBtn.Tag := 0;
  LBtn.Caption := LBtnCaptions[0];
  LBtn.OnClick := F.DoHbButtonClick;
  F.FHBDeckButtons[0] := LBtn;

  F.FHBCommitBtn := TSpeedButton.Create(F.FHBDeckPanel);
  F.FHBCommitBtn.Parent := F.FHBDeckPanel;
  F.FHBCommitBtn.Align := alLeft;
  F.FHBCommitBtn.Width := 75;
  F.FHBCommitBtn.Tag := 100;
  F.FHBCommitBtn.Caption := 'Enter: Commit';
  F.FHBCommitBtn.OnClick := F.DoHbButtonClick;

  F.FHBRejectBtn := TSpeedButton.Create(F.FHBDeckPanel);
  F.FHBRejectBtn.Parent := F.FHBDeckPanel;
  F.FHBRejectBtn.Align := alLeft;
  F.FHBRejectBtn.Width := 70;
  F.FHBRejectBtn.Tag := 101;
  F.FHBRejectBtn.Caption := 'Esc: Reject';
  F.FHBRejectBtn.OnClick := F.DoHbButtonClick;

  F.FHBExtractBtn := TSpeedButton.Create(F.FHBDeckPanel);
  F.FHBExtractBtn.Parent := F.FHBDeckPanel;
  F.FHBExtractBtn.Align := alLeft;
  F.FHBExtractBtn.Width := 115;
  F.FHBExtractBtn.Tag := 102;
  F.FHBExtractBtn.Caption := '🚩 存为避坑经验';
  F.FHBExtractBtn.Visible := False;
  F.FHBExtractBtn.OnClick := F.DoHbButtonClick;

  // WO-20260924-0049 P-4: share-to-hub consent. Unchecked by default — a
  // lesson only reaches the public PG hub when the human opts in explicitly.
  F.FHBShareConsentChk := TCheckBox.Create(F.FHBDeckPanel);
  F.FHBShareConsentChk.Parent := F.FHBDeckPanel;
  F.FHBShareConsentChk.Align := alLeft;
  F.FHBShareConsentChk.Width := 132;
  F.FHBShareConsentChk.Caption := '愿分享到公共库';
  F.FHBShareConsentChk.Checked := False;
  F.FHBShareConsentChk.Visible := False;
  F.FHBShareConsentChk.Font.Size := 8;
  F.FHBShareConsentChk.Hint :=
    '默认不勾。勾选后本条经验经脱敏推送到 Difference Commons 公共库（PG），' +
    '其他客户端的 Ghosts 才能命中；不勾仅保存在本机。';
  F.FHBShareConsentChk.ShowHint := True;

  F.FHBFullscreenBtn := TSpeedButton.Create(F.FHBDeckPanel);
  F.FHBFullscreenBtn.Parent := F.FHBDeckPanel;
  F.FHBFullscreenBtn.Align := alLeft;
  F.FHBFullscreenBtn.Width := 75;
  F.FHBFullscreenBtn.Tag := 103;
  F.FHBFullscreenBtn.Caption := 'F11: 沉浸';
  F.FHBFullscreenBtn.OnClick := F.DoHbButtonClick;

  F.FHBDeckStatusLabel := TLabel.Create(F.FHBDeckPanel);
  F.FHBDeckStatusLabel.Parent := F.FHBDeckPanel;
  F.FHBDeckStatusLabel.Align := alClient;
  F.FHBDeckStatusLabel.Layout := tlCenter;
  F.FHBDeckStatusLabel.Font.Size := 8;
  F.FHBDeckStatusLabel.Caption := ' [HB Ready] Keyboard 0-9 / Enter / Esc active';
end;

procedure DoHbButtonClick(AForm: TAsWishMainForm; Sender: TObject);
var
  LTag: Integer;
begin
  if not (Sender is TSpeedButton) then Exit;
  LTag := TSpeedButton(Sender).Tag;
  case LTag of
    0: TriggerHbBack(AForm);
    1..7: TriggerHbCandidate(AForm, LTag);
    8: TriggerHbRegenerate(AForm);
    9: TriggerHbOverride(AForm);
    100: TriggerHbCommit(AForm);
    101: TriggerHbReject(AForm);
    102: TriggerHbExtractLesson(AForm);
    103: TMainFormHBCrack(AForm).ToggleFullscreenReview;
  end;
end;

procedure DoFormKeyDown(AForm: TAsWishMainForm; Sender: TObject; var Key: Word; Shift: TShiftState);
var
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if (F.ActiveControl is TCustomEdit) or (F.ActiveControl is TCustomMemo) or
     (F.ActiveControl is TCustomComboBox) then
    Exit;

  if Key = VK_F11 then
  begin
    F.ToggleFullscreenReview;
    Key := 0;
    Exit;
  end;

  // WO-0039 B-1: WebView2 owns its own keys; form-level shortcuts must not
  // swallow or double-fire 0-9/Enter/Esc while focus is inside the browser.
  if F.ActiveControl is TCustomEdgeBrowser then
    Exit;

  case Key of
    Ord('1')..Ord('7'):
    begin
      TriggerHbCandidate(AForm, Key - Ord('0'));
      Key := 0;
    end;
    VK_NUMPAD1..VK_NUMPAD7:
    begin
      TriggerHbCandidate(AForm, Key - VK_NUMPAD0);
      Key := 0;
    end;
    Ord('8'), VK_NUMPAD8:
    begin
      TriggerHbRegenerate(AForm);
      Key := 0;
    end;
    Ord('9'), VK_NUMPAD9:
    begin
      TriggerHbOverride(AForm);
      Key := 0;
    end;
    Ord('0'), VK_NUMPAD0:
    begin
      TriggerHbBack(AForm);
      Key := 0;
    end;
    VK_RETURN:
    begin
      if (F.FHBBinding <> nil) and (F.FHBBinding.LastChangeSetId <> '') then
      begin
        TriggerHbCommit(AForm);
        Key := 0;
      end;
    end;
    VK_ESCAPE:
    begin
      if (F.FHBBinding <> nil) and (F.FHBBinding.LastChangeSetId <> '') then
      begin
        TriggerHbReject(AForm);
        Key := 0;
      end;
    end;
  end;
end;

procedure TriggerHbCandidate(AForm: TAsWishMainForm; AIndex: Integer);
var
  LIntents: TArray<TCandidateIntent>;
  LCsId, LReviewHtml, LRev: string;
  LAct: THbChoiceAction;
  LTrace: TEhaiTraceRecord;
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.FHBBinding = nil then Exit;
  LCsId := '';
  if F.FController <> nil then
  begin
    LIntents := F.FController.ListCandidateIntents;
    if (AIndex - 1 >= 0) and (AIndex - 1 < Length(LIntents)) then
      LCsId := LIntents[AIndex - 1].NodeId;
  end;

  LAct := THbChoiceAction.Create(cakCandidate, AIndex, 'Candidate ' + IntToStr(AIndex), 0, cisKeyboard,
    eokNone, esHuman, eipJudge, LCsId);
  LTrace := F.FHBBinding.ProcessHbAction(LAct, LCsId);

  // WO-0039 B-5: surface the review summary (previously computed then dropped).
  LRev := F.FHBBinding.LastReviewText;
  if Length(LRev) > 80 then
    LRev := Copy(LRev, 1, 80) + '...';
  UpdateHbDeckStatus(AForm, Format('[Candidate %d] %s | CsId: %s | %s',
    [AIndex, LRev, F.FHBBinding.LastChangeSetId, LTrace.TraceId]));
  if F.FProjectService <> nil then
  begin
    LReviewHtml := TPath.Combine(F.FProjectService.AsWishPath, 'html\changeset-review.html');
    if TFile.Exists(LReviewHtml) then
      F.OpenView(TShellObjectRef.Make('changeset-review', 'html', 'ChangeSet Review', LReviewHtml));
  end;
end;

procedure TriggerHbRegenerate(AForm: TAsWishMainForm);
var
  LAct: THbChoiceAction;
  LTrace: TEhaiTraceRecord;
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.FHBBinding = nil then Exit;
  LAct := THbChoiceAction.Create(cakRegenerate, 8, 'Regenerate', 0, cisKeyboard,
    eokNone, esHuman, eipProvide);
  LTrace := F.FHBBinding.ProcessHbAction(LAct);
  UpdateHbDeckStatus(AForm, Format('[Regenerate 8] Trace: %s | Prompt exported', [LTrace.TraceId]));
end;

procedure TriggerHbOverride(AForm: TAsWishMainForm);
var
  LInput: string;
  LAct: THbChoiceAction;
  LTrace: TEhaiTraceRecord;
  LIsFrameRejection: Boolean;
  LReviewHtml: string;
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.FHBBinding = nil then Exit;
  LInput := '';
  if not InputQuery('HB Human Override / Frame Rejection',
    'Enter natural language intent or prefix with "[reframe]" to reject framing:', LInput) then
    Exit;
  if LInput.Trim = '' then Exit;

  LIsFrameRejection := LInput.StartsWith('[reframe]') or LInput.StartsWith('reject:');
  if LIsFrameRejection then
    LAct := THbChoiceAction.Create(cakFreeInput, 9, LInput, 0, cisKeyboard,
      eokFrameRejection, esHuman, eipProvide)
  else
    LAct := THbChoiceAction.Create(cakFreeInput, 9, LInput, 0, cisKeyboard,
      eokAlternativeExpression, esHuman, eipProvide);

  LTrace := F.FHBBinding.ProcessHbAction(LAct);
  UpdateHbDeckStatus(AForm, Format('[Override 9] Trace: %s | CsId: %s',
    [LTrace.TraceId, F.FHBBinding.LastChangeSetId]));

  if F.FProjectService <> nil then
  begin
    LReviewHtml := TPath.Combine(F.FProjectService.AsWishPath, 'html\changeset-review.html');
    if TFile.Exists(LReviewHtml) then
      F.OpenView(TShellObjectRef.Make('changeset-review', 'html', 'ChangeSet Review', LReviewHtml));
  end;
end;

procedure TriggerHbBack(AForm: TAsWishMainForm);
var
  LAct: THbChoiceAction;
  LTrace: TEhaiTraceRecord;
  LIndexHtml: string;
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.FHBBinding = nil then Exit;
  LAct := THbChoiceAction.Create(cakBack, 0, 'Back', 0, cisKeyboard,
    eokNone, esHuman, eipInform);
  LTrace := F.FHBBinding.ProcessHbAction(LAct);
  UpdateHbDeckStatus(AForm, Format('[Back 0] Trace: %s | Returned to index', [LTrace.TraceId]));

  if F.FProjectService <> nil then
  begin
    LIndexHtml := TPath.Combine(F.FProjectService.AsWishPath, 'html\index.html');
    if TFile.Exists(LIndexHtml) then
      F.OpenView(TShellObjectRef.Make('index-html', 'html', 'Index', LIndexHtml));
  end;
end;

procedure TriggerHbCommit(AForm: TAsWishMainForm);
var
  LCsId, LRationale: string;
  LSuccess: Boolean;
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.FHBBinding = nil then Exit;
  LCsId := F.FHBBinding.LastChangeSetId;
  if LCsId = '' then
  begin
    UpdateHbDeckStatus(AForm, '[Commit Gate] No active ChangeSet selected to commit');
    Exit;
  end;

  LRationale := 'Accepted via Desktop GUI Commitment Gate';
  LSuccess := F.FHBBinding.ExecuteCommitmentGate(LCsId, LRationale);
  if LSuccess then
  begin
    F.FLastGateCsId := LCsId;
    F.FLastGateRationale := LRationale;
    SetHbExtractControlsVisible(AForm, True);
    UpdateHbDeckStatus(AForm, Format('[Commit Gate ACCEPTED] ChangeSet %s committed across boundary [🚩 存为避坑经验]', [LCsId]));
    if F.FProjectService <> nil then
      F.OpenAndScanAsync(F.FProjectService.ProjectPath, False);
  end
  else
    UpdateHbDeckStatus(AForm, Format('[Commit Gate FAILED] Could not commit ChangeSet %s', [LCsId]));
end;

procedure TriggerHbReject(AForm: TAsWishMainForm);
var
  LCsId, LRationale: string;
  LSuccess: Boolean;
  LDecHtml: string;
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.FHBBinding = nil then Exit;
  LCsId := F.FHBBinding.LastChangeSetId;
  if LCsId = '' then
  begin
    UpdateHbDeckStatus(AForm, '[Reject Gate] No active ChangeSet selected to reject');
    Exit;
  end;

  LRationale := 'Rejected via Desktop GUI Gate';
  LSuccess := F.FHBBinding.ExecuteReject(LCsId, LRationale);
  if LSuccess then
  begin
    F.FLastGateCsId := LCsId;
    F.FLastGateRationale := LRationale;
    SetHbExtractControlsVisible(AForm, True);
    UpdateHbDeckStatus(AForm, Format('[Reject Gate RECORDED] ChangeSet %s rejected (Spec untouched) [🚩 存为避坑经验]', [LCsId]));
    if F.FProjectService <> nil then
    begin
      LDecHtml := TPath.Combine(F.FProjectService.AsWishPath, 'html\decisions.html');
      if TFile.Exists(LDecHtml) then
        F.OpenView(TShellObjectRef.Make('decisions-html', 'html', 'Decisions', LDecHtml));
    end;
  end
  else
    UpdateHbDeckStatus(AForm, Format('[Reject Gate FAILED] Could not reject ChangeSet %s', [LCsId]));
end;

procedure TriggerHbExtractLesson(AForm: TAsWishMainForm);
var
  LCsId: string;
  LLesson: TSpecCommonsLesson;
  LYamlPath: string;
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.FController = nil then Exit;
  LCsId := F.FLastGateCsId;
  if LCsId = '' then
  begin
    UpdateHbDeckStatus(AForm, '[Commons] No recent gate rejection or override changeset to extract');
    Exit;
  end;

  LLesson := F.FController.ExtractCommonsLesson(LCsId, F.FLastGateRationale, GetHBShareConsent(AForm));
  if LLesson.Id <> '' then
  begin
    LYamlPath := TPath.Combine(F.FProjectService.AsWishPath, 'commons\' + LLesson.Id + '.yaml');
    if LLesson.PublishConsent then
      UpdateHbDeckStatus(AForm, Format('[Commons 🚩] Lesson %s drafted: %s —— 已勾选，将经脱敏推送公共库',
        [LLesson.Id, LLesson.Title]))
    else
      UpdateHbDeckStatus(AForm, Format('[Commons 🚩] Lesson %s drafted: %s —— 仅存本机，未推送公共库',
        [LLesson.Id, LLesson.Title]));
    if TFile.Exists(LYamlPath) then
      // Open preview within shell host preview panel (OpenView, WO-0043 F-4)
      F.OpenView(TShellObjectRef.Make(LLesson.Id, 'yaml', LLesson.Title, LYamlPath));
  end;
end;

procedure SetHbExtractControlsVisible(AForm: TAsWishMainForm; const AVisible: Boolean);
var
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.FHBExtractBtn <> nil then
  begin
    F.FHBExtractBtn.Visible := AVisible;
    F.FHBExtractBtn.Enabled := AVisible;
  end;
  // A new gate decision starts a fresh opt-in decision, so a stale checkbox
  // from the previous lesson must not silently carry consent forward.
  if F.FHBShareConsentChk <> nil then
  begin
    F.FHBShareConsentChk.Visible := AVisible;
    F.FHBShareConsentChk.Checked := False;
  end;
end;

function GetHBShareConsent(AForm: TAsWishMainForm): Boolean;
var
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  Result := (F.FHBShareConsentChk <> nil) and F.FHBShareConsentChk.Checked;
end;

procedure TriggerExtractLesson(AForm: TAsWishMainForm);
begin
  TriggerHbExtractLesson(AForm);
end;

procedure UpdateHbDeckStatus(AForm: TAsWishMainForm; const AMsg: string);
var
  F: TMainFormHBCrack;
begin
  F := TMainFormHBCrack(AForm);
  if F.FHBDeckStatusLabel <> nil then
    F.FHBDeckStatusLabel.Caption := ' ' + AMsg;
  F.SetStatusMessage(AMsg);
end;

end.
