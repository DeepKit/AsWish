{******************************************************************************
  AsWish.MainForm.Ghosts
  WO-20261207-0110 P2: Ghosts chips + fullscreen review extracted from MainForm.
******************************************************************************}
unit AsWish.MainForm.Ghosts;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.Buttons,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  AsWish.MainForm;

type
  TMainFormGhostsCrack = class(TAsWishMainForm);

procedure BuildGhostsUI(AForm: TAsWishMainForm);
procedure UpdateGhosts(AForm: TAsWishMainForm; const AText: string; const ANodes: TArray<string>);
procedure ClearGhosts(AForm: TAsWishMainForm);
procedure DoGhostChipCloseClick(AForm: TAsWishMainForm; Sender: TObject);
procedure ToggleFullscreenReview(AForm: TAsWishMainForm);

implementation

uses
  AsWish.Models;

procedure BuildGhostsUI(AForm: TAsWishMainForm);
var
  I: Integer;
  LChip: TPanel;
  LLbl: TLabel;
  LClose: TSpeedButton;
  F: TMainFormGhostsCrack;
begin
  F := TMainFormGhostsCrack(AForm);
  if F.BottomPanel = nil then Exit;

  F.FGhostsPanel := TPanel.Create(AForm);
  F.FGhostsPanel.Parent := F.BottomPanel;
  F.FGhostsPanel.Align := alTop;
  F.FGhostsPanel.Height := 26;
  F.FGhostsPanel.BevelOuter := bvNone;
  F.FGhostsPanel.Color := $00E6F0FA;
  F.FGhostsPanel.Visible := False;

  for I := 0 to 2 do
  begin
    LChip := TPanel.Create(F.FGhostsPanel);
    LChip.Parent := F.FGhostsPanel;
    LChip.Align := alLeft;
    LChip.Width := 260;
    LChip.BevelOuter := bvNone;
    LChip.Color := $00D2E5F8;
    LChip.Visible := False;
    LChip.Tag := I;

    LClose := TSpeedButton.Create(LChip);
    LClose.Parent := LChip;
    LClose.Align := alRight;
    LClose.Width := 18;
    LClose.Caption := '×';
    LClose.Flat := True;
    LClose.Tag := I;
    LClose.OnClick := F.DoGhostChipCloseClick;
    F.FGhostsCloseBtns[I] := LClose;

    LLbl := TLabel.Create(LChip);
    LLbl.Parent := LChip;
    LLbl.Align := alClient;
    LLbl.Layout := tlCenter;
    LLbl.Font.Size := 8;
    LLbl.Caption := '';
    F.FGhostsLabels[I] := LLbl;

    F.FGhostsChips[I] := LChip;
  end;
end;

procedure UpdateGhosts(AForm: TAsWishMainForm; const AText: string; const ANodes: TArray<string>);
var
  LMatches: TArray<TSpecCommonsLesson>;
  I, LLimit: Integer;
  LChipText: string;
  F: TMainFormGhostsCrack;
begin
  F := TMainFormGhostsCrack(AForm);
  if (F.FController = nil) or (F.FController.Commons = nil) or (F.FGhostsPanel = nil) then Exit;
  if Trim(AText) = '' then
  begin
    ClearGhosts(AForm);
    Exit;
  end;

  LMatches := F.FController.Commons.FindMatchingLessons(AText, ANodes);
  if Length(LMatches) = 0 then
  begin
    ClearGhosts(AForm);
    Exit;
  end;

  LLimit := Length(LMatches);
  if LLimit > 3 then LLimit := 3;

  for I := 0 to 2 do
  begin
    if I < LLimit then
    begin
      LChipText := Format('这类分叉曾错在 %s（%s）', [LMatches[I].Title, LMatches[I].Id]);
      if SameText(LMatches[I].AnchorKind, 'narrative') then
        LChipText := LChipText + ' [经验总结，非可复核记录]';
      F.FGhostsLabels[I].Caption := ' ' + LChipText;
      F.FGhostsLabels[I].Hint := LMatches[I].HumanTakeaway;
      F.FGhostsLabels[I].ShowHint := True;
      F.FGhostsChips[I].Width := F.Canvas.TextWidth(LChipText) + 36;
      F.FGhostsChips[I].Visible := True;
    end
    else
      F.FGhostsChips[I].Visible := False;
  end;
  F.FGhostsPanel.Visible := True;
end;

procedure ClearGhosts(AForm: TAsWishMainForm);
var
  I: Integer;
  F: TMainFormGhostsCrack;
begin
  F := TMainFormGhostsCrack(AForm);
  if F.FGhostsPanel = nil then Exit;
  for I := 0 to 2 do
    if F.FGhostsChips[I] <> nil then
      F.FGhostsChips[I].Visible := False;
  F.FGhostsPanel.Visible := False;
end;

procedure DoGhostChipCloseClick(AForm: TAsWishMainForm; Sender: TObject);
var
  LTag, I: Integer;
  LAnyVisible: Boolean;
  F: TMainFormGhostsCrack;
begin
  F := TMainFormGhostsCrack(AForm);
  if not (Sender is TSpeedButton) then Exit;
  LTag := TSpeedButton(Sender).Tag;
  if (LTag >= 0) and (LTag <= 2) and (F.FGhostsChips[LTag] <> nil) then
    F.FGhostsChips[LTag].Visible := False;

  LAnyVisible := False;
  for I := 0 to 2 do
    if (F.FGhostsChips[I] <> nil) and F.FGhostsChips[I].Visible then
    begin
      LAnyVisible := True;
      Break;
    end;
  if not LAnyVisible and (F.FGhostsPanel <> nil) then
    F.FGhostsPanel.Visible := False;
end;

procedure ToggleFullscreenReview(AForm: TAsWishMainForm);
var
  F: TMainFormGhostsCrack;
begin
  F := TMainFormGhostsCrack(AForm);
  F.FIsFullscreenReview := not F.FIsFullscreenReview;
  if F.FIsFullscreenReview then
  begin
    if F.LeftPanel <> nil then F.FSavedLeftVisible := F.LeftPanel.Visible;
    if F.RightPanel <> nil then F.FSavedRightVisible := F.RightPanel.Visible;
    if F.LeftPanel <> nil then F.LeftPanel.Visible := False;
    if F.LeftSplitter <> nil then F.LeftSplitter.Visible := False;
    if F.RightPanel <> nil then F.RightPanel.Visible := False;
    if F.RightSplitter <> nil then F.RightSplitter.Visible := False;
    if F.FHBFullscreenBtn <> nil then F.FHBFullscreenBtn.Caption := 'F11: 还原';
    F.UpdateHbDeckStatus('[沉浸 Review 模式已开启] 左右面板已隐藏，按 F11 还原');
  end
  else
  begin
    if F.LeftPanel <> nil then F.LeftPanel.Visible := F.FSavedLeftVisible;
    if F.LeftSplitter <> nil then F.LeftSplitter.Visible := F.FSavedLeftVisible;
    if F.RightPanel <> nil then F.RightPanel.Visible := F.FSavedRightVisible;
    if F.RightSplitter <> nil then F.RightSplitter.Visible := F.FSavedRightVisible;
    if F.FHBFullscreenBtn <> nil then F.FHBFullscreenBtn.Caption := 'F11: 沉浸';
    F.UpdateHbDeckStatus('[沉浸 Review 模式已退出] 左右面板已还原');
  end;
end;

end.
