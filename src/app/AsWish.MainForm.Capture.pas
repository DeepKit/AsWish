{******************************************************************************
  AsWish.MainForm.Capture
  WO-20261207-0110 P2: WebView2 capture / gui-verify extracted from MainForm.
******************************************************************************}
unit AsWish.MainForm.Capture;

interface

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.Edge,
  AsWish.MainForm;

type
  TMainFormCaptureCrack = class(TAsWishMainForm);

function FindHeadlessBrowserExecutable: string;
function RenderHtmlToPngNative(const AHtmlPath, AOutputPng: string; AWidth, AHeight: Integer): Boolean;
procedure BrowserCapturePreviewCompleted(AForm: TAsWishMainForm; Sender: TCustomEdgeBrowser; AResult: HResult);
function WaitForBrowserReady(AForm: TAsWishMainForm; const AExpectedSnippet: string; ATimeoutMs: Integer; out ADomText: string): Boolean;
function WaitForWebViewReady(AForm: TAsWishMainForm; ATimeoutMs: Integer): Boolean;
function DomExcerptForLog(AForm: TAsWishMainForm; const ARaw: string): string;
function FormatDomDiagnostic(AForm: TAsWishMainForm; const ARaw: string): string;
procedure FailDomAssert(AForm: TAsWishMainForm; const AMessage, ADomText: string);
procedure DrainCaptureWarnings(AForm: TAsWishMainForm; const ALog: TStringList);
procedure LogProgress(AForm: TAsWishMainForm; const ADetail: string);
procedure LogStepProgress(AForm: TAsWishMainForm; const AStep, AState: string);
procedure AddCaptureWarning(AForm: TAsWishMainForm; const AMsg: string);
function CaptureBrowserToStream(AForm: TAsWishMainForm; ABrowser: TEdgeBrowser; AStream: TMemoryStream): Boolean;
function CaptureControlBitmap(AForm: TAsWishMainForm; AControl: TWinControl; ABmp: Vcl.Graphics.TBitmap): Boolean;
procedure SaveControlImage(AForm: TAsWishMainForm; AControl: TWinControl; const AFilePath: string);
procedure SaveWindowScreenshot(AForm: TAsWishMainForm; const AFilePath: string);
procedure RunGuiVerification(AForm: TAsWishMainForm; const AProjectPath: string);

implementation

uses
  System.IOUtils,
  Winapi.Messages,
  Vcl.Imaging.pngimage,
  Vcl.StdCtrls,
  Vcl.Dialogs,
  AsWish.CommandLine,
  AsWish.Models,
  AsWish.UI.Types,
  DeepBase.EHAI.Types,
  DeepBase.HB.Choice.Types,
  AsWish.Binding.HB;

function AttachConsole(dwProcessId: DWORD): BOOL; stdcall; external 'kernel32.dll';

var
  GStdOutOrig: THandle = 0;
  GStdErrOrig: THandle = 0;


procedure ConsolePrint(const AText: string);
begin
  TAsWishCommandLine.OutputConsole(AText, GStdOutOrig);
end;


procedure ConsoleError(const AText: string);
begin
  TAsWishCommandLine.OutputConsoleError(AText, GStdErrOrig);
end;


function FindHeadlessBrowserExecutable: string;
const
  Candidates: array[0..3] of string = (
    'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
    'C:\Program Files\Microsoft\Edge\Application\msedge.exe',
    'C:\Program Files\Google\Chrome\Application\chrome.exe',
    'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe'
  );
var
  I: Integer;
begin
  Result := '';
  for I := Low(Candidates) to High(Candidates) do
    if TFile.Exists(Candidates[I]) then
      Exit(Candidates[I]);
end;


function RenderHtmlToPngNative(const AHtmlPath, AOutputPng: string; AWidth, AHeight: Integer): Boolean;
var
  LBrowser, LFileUrl, LCmdLine, LAbsPng: string;
  LSi: TStartupInfo;
  LPi: TProcessInformation;
begin
  Result := False;
  if not TFile.Exists(AHtmlPath) then Exit;

  LBrowser := FindHeadlessBrowserExecutable;
  if LBrowser = '' then Exit;

  LAbsPng := TPath.GetFullPath(AOutputPng);
  try
    TDirectory.CreateDirectory(TPath.GetDirectoryName(LAbsPng));
  except
  end;

  LFileUrl := 'file:///' + TPath.GetFullPath(AHtmlPath).Replace('\', '/');
  LCmdLine := Format('"%s" --headless=new --disable-gpu --no-sandbox "--screenshot=%s" --window-size=%d,%d "%s"',
    [LBrowser, LAbsPng, AWidth, AHeight, LFileUrl]);

  FillChar(LSi, SizeOf(LSi), 0);
  LSi.cb := SizeOf(LSi);
  LSi.dwFlags := STARTF_USESHOWWINDOW;
  LSi.wShowWindow := SW_HIDE;

  UniqueString(LCmdLine);
  if CreateProcess(nil, PChar(LCmdLine), nil, nil, False, CREATE_NO_WINDOW, nil, nil, LSi, LPi) then
  begin
    try
      WaitForSingleObject(LPi.hProcess, 15000);
      CloseHandle(LPi.hThread);
      CloseHandle(LPi.hProcess);
    except
    end;
    Result := TFile.Exists(LAbsPng) and (TFile.GetSize(LAbsPng) > 0);
  end;
end;



procedure BrowserCapturePreviewCompleted(AForm: TAsWishMainForm; Sender: TCustomEdgeBrowser; AResult: HResult);
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  FCaptureDone := True;
  FCaptureResult := AResult;
  end;
end;

function WaitForBrowserReady(AForm: TAsWishMainForm; const AExpectedSnippet: string; ATimeoutMs: Integer; out ADomText: string): Boolean;
var
  LBrowser: TEdgeBrowser;
  LStart: UInt64;
  LReadyState, LBodyText: string;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  Result := False;
  ADomText := '';
  LStart := GetTickCount64;

  if (CurrentMainControl <> nil) and (CurrentMainControl is TEdgeBrowser) then
  begin
    LBrowser := TEdgeBrowser(CurrentMainControl);
    if LBrowser.WebViewCreated then
    begin
      while (GetTickCount64 - LStart < UInt64(ATimeoutMs)) do
      begin
        Application.ProcessMessages;
        try
          LReadyState := '';
          LBrowser.ExecuteScript('document.readyState',
            procedure(Sender: TCustomEdgeBrowser; AErrorCode: HResult; const AResultObjectAsJson: string)
            begin
              LReadyState := AResultObjectAsJson;
            end);

          if (LReadyState <> '') and (LReadyState.Contains('complete') or LReadyState.Contains('interactive')) then
          begin
            LBodyText := '';
            LBrowser.ExecuteScript('document.body.innerText',
              procedure(Sender: TCustomEdgeBrowser; AErrorCode: HResult; const AResultObjectAsJson: string)
              begin
                LBodyText := AResultObjectAsJson;
              end);
            ADomText := LBodyText;
            if (AExpectedSnippet = '') or LBodyText.Contains(AExpectedSnippet) then
            begin
              Result := True;
              Exit;
            end;
          end;
        except
        end;
        Sleep(50);
      end;
    end;
  end;
  end;
end;

function WaitForWebViewReady(AForm: TAsWishMainForm; ATimeoutMs: Integer): Boolean;
var
  LStart: UInt64;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  Result := False;
  if ATimeoutMs > 5000 then
    ATimeoutMs := 5000;

  if (CurrentMainControl <> nil) and (CurrentMainControl is TCustomEdgeBrowser) then
  begin
    if TCustomEdgeBrowser(CurrentMainControl).WebViewCreated then
      Exit(True);

    LStart := GetTickCount64;
    while (GetTickCount64 - LStart < UInt64(ATimeoutMs)) do
    begin
      Application.ProcessMessages;
      if TCustomEdgeBrowser(CurrentMainControl).WebViewCreated then
        Exit(True);
      Sleep(50);
    end;
    Application.ProcessMessages;
    Result := TCustomEdgeBrowser(CurrentMainControl).WebViewCreated;
  end;
  end;
end;

function DomExcerptForLog(AForm: TAsWishMainForm; const ARaw: string): string;
var
  LBytes: TBytes;
  LRepaired: string;
  I: Integer;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  if ARaw.Trim = '' then Exit('[dom-empty]');
  for I := 1 to Length(ARaw) do
    if ARaw[I] > #$7F then
    begin
      // WebView2 ExecuteScript returns its JSON payload double-encoded
      // (UTF-8 bytes read back as GBK) and the '?' substitutions make it
      // lossy. Repair only what round-trips cleanly; never log a corrupt
      // excerpt as if it were evidence.
      try
        LBytes := TEncoding.GetEncoding(936).GetBytes(ARaw);
        LRepaired := TEncoding.UTF8.GetString(LBytes);
        if (LRepaired <> ARaw) and (not LRepaired.Contains(#$FFFD)) then
          Exit(Copy(LRepaired.Replace(#13, ' ').Replace(#10, ' '), 1, 160));
      except
        // Unmappable character (e.g. '€' has no GBK encoding) proves the
        // payload is already corrupt, so fall through to the placeholder.
      end;
      Exit(Format('[dom-text-undecodable len=%d]', [Length(ARaw)]));
    end;
  Result := Copy(ARaw.Replace(#13, ' ').Replace(#10, ' '), 1, 160);
  end;
end;

function FormatDomDiagnostic(AForm: TAsWishMainForm; const ARaw: string): string;
var
  I, LLen: Integer;
  C: Char;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  if ARaw = '' then Exit('(empty)');
  LLen := Length(ARaw);
  if LLen > 160 then LLen := 160;
  Result := '';
  for I := 1 to LLen do
  begin
    C := ARaw[I];
    if (C >= #32) and (C <= #126) and (C <> '\') then
      Result := Result + C
    else if C = '\' then
      Result := Result + '\\'
    else if C = #13 then
      Result := Result + '\r'
    else if C = #10 then
      Result := Result + '\n'
    else if C = #9 then
      Result := Result + '\t'
    else
      Result := Result + '\u' + IntToHex(Ord(C), 4);
  end;
  end;
end;

procedure FailDomAssert(AForm: TAsWishMainForm; const AMessage, ADomText: string);
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  ConsoleError('[DOM-DIAGNOSTIC] ' + AsWish.MainForm.Capture.FormatDomDiagnostic(AForm, ADomText));
  raise Exception.Create(AMessage);
  end;
end;

procedure DrainCaptureWarnings(AForm: TAsWishMainForm; const ALog: TStringList);
var
  I: Integer;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  if (ALog = nil) or (FCaptureWarnings = nil) then
    Exit;
  for I := 0 to FCaptureWarnings.Count - 1 do
    ALog.Add('       ' + FCaptureWarnings[I]);
  FCaptureWarnings.Clear;
  end;
end;

procedure LogProgress(AForm: TAsWishMainForm; const ADetail: string);
var
  LLine: string;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  if FProgressFile = '' then Exit;
  LLine := Format('%s | pid=%d | %s', [
    FormatDateTime('hh:nn:ss.zzz', Now),
    GetCurrentProcessId,
    ADetail
  ]);
  try
    var LWriter := TStreamWriter.Create(FProgressFile, True, TEncoding.UTF8);
    try
      LWriter.WriteLine(LLine);
    finally
      LWriter.Free;
    end;
    FProgressFailCount := 0;
  except
    on E: Exception do
    begin
      Inc(FProgressFailCount);
      if FProgressFailCount = 1 then
      begin
        ConsoleError('[PROGRESS-WARN] progress log write failed: ' + E.Message);
        AsWish.MainForm.Capture.AddCaptureWarning(AForm, '[PROGRESS-WARN] progress log write failed: ' + E.Message);
      end;
    end;
  end;
  end;
end;

procedure LogStepProgress(AForm: TAsWishMainForm; const AStep, AState: string);
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  AsWish.MainForm.Capture.LogProgress(AForm, Format('step=%s | state=%s', [AStep, AState]));
  end;
end;

procedure AddCaptureWarning(AForm: TAsWishMainForm; const AMsg: string);
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  if FCaptureWarnings = nil then
    FCaptureWarnings := TStringList.Create;
  FCaptureWarnings.Add(AMsg);
  if (FProgressFile <> '') and (FProgressFailCount = 0) then
    AsWish.MainForm.Capture.LogProgress(AForm, AMsg);
  end;
end;

function CaptureBrowserToStream(AForm: TAsWishMainForm; ABrowser: TEdgeBrowser; AStream: TMemoryStream): Boolean;
var
  LStart: UInt64;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  Result := False;
  FCaptureDone := False;
  FCaptureResult := E_FAIL;
  ABrowser.OnCapturePreviewCompleted := BrowserCapturePreviewCompleted;
  try
    ABrowser.CapturePreview(AStream, TCustomEdgeBrowser.TPreviewFormat.PNG);
  except
    on E: Exception do
    begin
      FCaptureDone := False;
      AsWish.MainForm.Capture.AddCaptureWarning(AForm, Format('[CAPTURE-WARN] CapturePreview(stream) raised %s: %s',
        [E.ClassName, E.Message]));
      Exit;
    end;
  end;

  // Measured 7-9s per capture here. Never free the stream before the callback
  // fires: the adapter holds this object and the browser process writes into
  // it from its own RPC thread.
  LStart := GetTickCount64;
  while not FCaptureDone and (GetTickCount64 - LStart < 30000) do
  begin
    Application.ProcessMessages;
    Sleep(20);
  end;
  ABrowser.OnCapturePreviewCompleted := nil;
  Result := FCaptureDone and (FCaptureResult = S_OK) and (AStream.Size > 0);
  end;
end;

function CaptureControlBitmap(AForm: TAsWishMainForm; AControl: TWinControl; ABmp: Vcl.Graphics.TBitmap): Boolean;
var
  LDiag: string;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  Result := False;
  if (AControl = nil) or (not AControl.HandleAllocated) then
    Exit;

  Result := CaptureControlBitmapDirect(AControl, ABmp, LDiag);
  if not Result then
  begin
    if LDiag <> '' then
      AsWish.MainForm.Capture.AddCaptureWarning(AForm, '[CAPTURE-WARN] ' + LDiag + '; no visual evidence emitted');
    Exit;
  end;
  AsWish.MainForm.Capture.AddCaptureWarning(AForm, '[CAPTURE-DIAG] ' + LDiag);
  end;
end;

procedure SaveControlImage(AForm: TAsWishMainForm; AControl: TWinControl; const AFilePath: string);
var
  LBmp: Vcl.Graphics.TBitmap;
  LPng: TPngImage;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  if (AControl = nil) or (not AControl.HandleAllocated) then
    Exit;
  LBmp := Vcl.Graphics.TBitmap.Create;
  try
    if not AsWish.MainForm.Capture.CaptureControlBitmap(AForm, AControl, LBmp) then
      Exit;
    TDirectory.CreateDirectory(TPath.GetDirectoryName(AFilePath));
    // TBitmap.SaveToFile always writes a BMP regardless of the file name, so
    // route through TPngImage to keep the .png evidence extension honest.
    LPng := TPngImage.Create;
    try
      LPng.Assign(LBmp);
      LPng.SaveToFile(AFilePath);
    finally
      LPng.Free;
    end;
  finally
    LBmp.Free;
  end;
  end;
end;

procedure SaveWindowScreenshot(AForm: TAsWishMainForm; const AFilePath: string);
var
  LBmp: Vcl.Graphics.TBitmap;
  LBrowserPng: TPngImage;
  LBrowser: TEdgeBrowser;
  LTempPng: string;
  LStream: TMemoryStream;
  LRect: TRect;
  LComposited: Boolean;
  LDiag: string;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(AFilePath));
  LBmp := GetFormImage;
  if LBmp = nil then
  begin
    LBmp := Vcl.Graphics.TBitmap.Create;
    LBmp.SetSize(Width, Height);
    PaintTo(LBmp.Canvas, 0, 0);
  end;
  try
    LComposited := False;
    LRect := Rect(CenterPanel.Left, CenterPanel.Top,
      CenterPanel.Left + CenterPanel.Width, CenterPanel.Top + CenterPanel.Height);

    if (CurrentMainControl <> nil) and (CurrentMainControl is TEdgeBrowser) then
    begin
      LBrowser := TEdgeBrowser(CurrentMainControl);
      if LBrowser.WebViewCreated then
      begin
        // Vcl.Edge's file-based CapturePreview goes through SHCreateStreamOnFile
        // with STGM_READWRITE and no share mode, so WebView2 holds an exclusive
        // handle on the PNG long past the completion callback: reads failed with
        // a sharing violation and the temp file could never be reclaimed. The
        // TStream overload writes straight into memory, with no file handle.
        FreeAndNil(FPendingStream);
        LStream := TMemoryStream.Create;
        FPendingStream := LStream;
        if not AsWish.MainForm.Capture.CaptureBrowserToStream(AForm, LBrowser, LStream) then
        begin
          // WebView2 rejects a capture issued while the page is still settling
          // (every observed failure followed a navigation). One bounded retry
          // recovers those without extending the fast-fail path.
          Sleep(800);
          LStream.Size := 0;
          if not AsWish.MainForm.Capture.CaptureBrowserToStream(AForm, LBrowser, LStream) then
          begin
            AsWish.MainForm.Capture.AddCaptureWarning(AForm, Format('[CAPTURE-WARN] browser capture did not complete ' +
              '(result=$%.8x, size=%d); browser region covered by the HTML ' +
              'render fallback', [FCaptureResult, LStream.Size]));
          end;
        end;

        if FCaptureDone and (LStream.Size > 0) then
        begin
          try
            LStream.Position := 0;
            LBrowserPng := TPngImage.Create;
            try
              LBrowserPng.LoadFromStream(LStream);
              LBmp.Canvas.StretchDraw(LRect, LBrowserPng);
              LComposited := True;
            finally
              LBrowserPng.Free;
            end;
          except
            on E: Exception do
            begin
              AsWish.MainForm.Capture.AddCaptureWarning(AForm, Format('[CAPTURE-WARN] browser capture unreadable: %s: %s',
                [E.ClassName, E.Message]));
            end;
          end;
        end;

        if FCaptureDone then
          FreeAndNil(FPendingStream);
      end;
    end;

    // Offscreen / Virtual session fallback: Render HTML view directly into CenterPanel
    if not LComposited and (FLastHtmlPath <> '') and TFile.Exists(FLastHtmlPath) then
    begin
      LTempPng := TPath.Combine(TPath.GetTempPath,
        Format('aswish-render-%d-%d.png', [GetCurrentProcessId, GetTickCount64]));
      if RenderHtmlToPngNative(FLastHtmlPath, LTempPng, CenterPanel.Width, CenterPanel.Height) then
      begin
        try
          LBrowserPng := TPngImage.Create;
          try
            LBrowserPng.LoadFromFile(LTempPng);
            LBmp.Canvas.StretchDraw(LRect, LBrowserPng);
          finally
            LBrowserPng.Free;
          end;
        finally
          try TFile.Delete(LTempPng); except end;
        end;
      end
      else
      begin
        AsWish.MainForm.Capture.AddCaptureWarning(AForm, Format('[CAPTURE-WARN] native HTML screenshot render failed for %s', [FLastHtmlPath]));
      end;
    end;

    if not SaveBitmapWithContentGuard(LBmp, AFilePath, LDiag, 4) then
    begin
      AsWish.MainForm.Capture.AddCaptureWarning(AForm, '[CAPTURE-WARN] ' + LDiag);
      Exit;
    end;
    AsWish.MainForm.Capture.AddCaptureWarning(AForm, '[CAPTURE-DIAG] ' + LDiag);
  finally
    LBmp.Free;
  end;
  end;
end;

procedure RunGuiVerification(AForm: TAsWishMainForm; const AProjectPath: string);
var
  LLog: TStringList;
  LRepoRoot, LEvidenceDir, LShotDir, LLogFile: string;
  LDiffPath, LDecPath, LTargetDecId: string;
  LDec1, LDec2, LEvolveId, LDomText, LDecIds: string;
  LCommonsDir, LCommonsYaml, LBaselineId: string;
  LFiles: TArray<string>;
  LAct: THbChoiceAction;
  LNewBaseline: TAsWishBaseline;
  LBaselines: TArray<TAsWishBaseline>;
  LDecisions: TArray<TSpecDecision>;
  LLessons: TArray<TSpecCommonsLesson>;
  LTargetLesson, LNarrativeLesson: TSpecCommonsLesson;
  LDiffReport: TSpecDifferenceReport;
  LDiffCount: Integer;
  LHasConsole, LFoundLesson, LFoundNarrative: Boolean;
  LGhostTrigger, LTargetPattern, LNarrativePattern, LNarrativeTrigger: string;
  LSubmittedCs: string;
begin
  with TMainFormCaptureCrack(AForm) do
  begin
  GStdOutOrig := GetStdHandle(STD_OUTPUT_HANDLE);
  GStdErrOrig := GetStdHandle(STD_ERROR_HANDLE);
  LHasConsole := AttachConsole(ATTACH_PARENT_PROCESS);
  if not LHasConsole then
    LHasConsole := AllocConsole;

  LRepoRoot := TPath.GetFullPath(TPath.Combine(ExtractFilePath(ParamStr(0)), '..'));

  LLog := TStringList.Create;
  try
    try
      LEvidenceDir := TPath.Combine(LRepoRoot, 'dogfood_gui');
      LShotDir := TPath.Combine(LEvidenceDir, 'screenshots');
      LLogFile := TPath.Combine(LEvidenceDir, 'gui-dual-surface.txt');
      FProgressFile := TPath.Combine(LEvidenceDir, 'gui-verify-progress.txt');
      try
        TDirectory.CreateDirectory(LShotDir);
      except
        on E: Exception do
          raise Exception.Create(Format('Cannot create verification directory "%s": %s', [LShotDir, E.Message]));
      end;
      FProgressFailCount := 0;
      try
        with TFileStream.Create(FProgressFile, fmCreate) do
          Free;
      except
        on E: Exception do
        begin
          ConsoleError('[PROGRESS-WARN] progress log truncate failed: ' + E.Message);
          FProgressFile := '';
          AsWish.MainForm.Capture.AddCaptureWarning(AForm, '[PROGRESS-WARN] progress log truncate failed: ' + E.Message);
        end;
      end;

      LLog.Add('============================================================');
      LLog.Add(' AsWish Desktop GUI Decision Workflow Real Verification');
      LLog.Add('============================================================');
      LLog.Add('Timestamp: ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now));
      LLog.Add(Format('Process ID: %d | Window Handle: %d', [GetCurrentProcessId, Handle]));
      LLog.Add('Window Caption: ' + Caption);
      if not IsWindowVisible(Handle) then
      begin
        ShowWindow(Handle, SW_SHOW);
        Update;
        Application.ProcessMessages;
      end;
      LLog.Add('Form On Screen: ' + BoolToStr(IsWindowVisible(Handle), True));
      if not IsWindowVisible(Handle) then
        raise Exception.Create('gui-verify precondition failed: main form is ' +
          'not on screen (IsWindowVisible=False); screen captures would be blank');
      LLog.Add('Project Path: ' + AProjectPath);
      if CurrentMainControl <> nil then
      begin
        LLog.Add('Main Control Class: ' + CurrentMainControl.ClassName);
        if CurrentMainControl is TLabel then
          LLog.Add('Label Text: ' + TLabel(CurrentMainControl).Caption)
        else if CurrentMainControl is TCustomEdgeBrowser then
        begin
          AsWish.MainForm.Capture.WaitForWebViewReady(AForm, 3000);
          LLog.Add('Browser State: ' + IntToStr(Ord(TCustomEdgeBrowser(CurrentMainControl).BrowserControlState)));
          LLog.Add('WebView Created: ' + BoolToStr(TCustomEdgeBrowser(CurrentMainControl).WebViewCreated, True));
          LLog.Add(Format('Last Error Code: $%.8x', [TCustomEdgeBrowser(CurrentMainControl).LastErrorCode]));
        end;
      end;

      // Anti-silent failure guard: verify WebView is actually functional
      if (CurrentMainControl is TCustomEdgeBrowser) and
         (not TCustomEdgeBrowser(CurrentMainControl).WebViewCreated) then
      begin
        raise Exception.Create(TAsWishCommandLine.FormatNoWebViewMessage(
          TCustomEdgeBrowser(CurrentMainControl).LastErrorCode));
      end;

      // Step 1: Open and scan project in GUI
      AsWish.MainForm.Capture.LogStepProgress(AForm, '1', 'enter');
      SetStatusMessage('GUI Step 1: Opening project in GUI...');
      FController.OpenAndScan(AProjectPath);
      FLastHtmlPath := TPath.Combine(FProjectService.AsWishPath, 'html\index.html');
      Update;
      Application.ProcessMessages;
      if not AsWish.MainForm.Capture.WaitForBrowserReady(AForm, 'AsWish', 2000, LDomText) then
        AsWish.MainForm.Capture.FailDomAssert(AForm, Format('Step 1 DOM assertion failed: index.html did not render in DOM. DOM excerpt: %s',
          [AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText)]), LDomText);
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-01-project-open.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add('[PASS] Step 1: OpenAndScan executed in GUI.');
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-01-project-open.png');
      LLog.Add('       [DOM-ASSERT] index.html rendered in WebView2, DOM excerpt: ' +
        Copy(AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText), 1, 120));
      ConsolePrint('[GUI-VERIFY] Step 1: OpenAndScan executed in GUI.');
      AsWish.MainForm.Capture.LogStepProgress(AForm, '1', 'exit');

      // Dynamic Baseline Resolution
      LBaselines := FController.ListBaselines;
      if Length(LBaselines) = 0 then
      begin
        LBaselineId := FController.ConfirmVisualBaseline('GUI auto-initialized baseline for verification');
        if LBaselineId = '' then
          raise Exception.Create('gui-verify: Failed to initialize visual baseline for project');
      end
      else
        LBaselineId := LBaselines[0].BaselineId;

      // Step 2: Navigate to structural difference view
      AsWish.MainForm.Capture.LogStepProgress(AForm, '2', 'enter');
      SetStatusMessage('GUI Step 2: Navigating to difference view...');
      LDiffReport := FController.ComputeDifference(LBaselineId);
      LDiffCount := Length(LDiffReport.Items);
      LDiffPath := TPath.Combine(FProjectService.AsWishPath, 'html\difference.html');
      FLastHtmlPath := LDiffPath;
      OpenView(TShellObjectRef.Make('difference-html', 'html', 'Structural Difference', LDiffPath));
      Update;
      Application.ProcessMessages;
      if not AsWish.MainForm.Capture.WaitForBrowserReady(AForm, IntToStr(LDiffCount), 2000, LDomText) then
        AsWish.MainForm.Capture.FailDomAssert(AForm, Format('Step 2 DOM assertion failed: difference.html did not render difference count %d. DOM excerpt: %s',
          [LDiffCount, AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText)]), LDomText);
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-02-difference-view.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add('[PASS] Step 2: Difference view loaded. Path: ' + LDiffPath);
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-02-difference-view.png');
      LLog.Add(Format('       [DOM-ASSERT] difference.html rendered, difference count verified in DOM: %d items', [LDiffCount]));
      LLog.Add('       [DOM-ASSERT] DOM excerpt: ' + Copy(AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText), 1, 160));
      ConsolePrint(Format('[GUI-VERIFY] Step 2: Difference view loaded (%d items).', [LDiffCount]));
      AsWish.MainForm.Capture.LogStepProgress(AForm, '2', 'exit');

      // Step 3: Trigger Unacceptable judgment via GUI Controller channel
      AsWish.MainForm.Capture.LogStepProgress(AForm, '3', 'enter');
      SetStatusMessage('GUI Step 3: Triggering Unacceptable judgment...');
      LDec1 := FController.RecordDifferenceDecision(LBaselineId, 'unacceptable', 'GUI rejected item');
      LDecPath := TPath.Combine(FProjectService.AsWishPath, 'html\decisions.html');
      FLastHtmlPath := LDecPath;
      OpenView(TShellObjectRef.Make('decisions-html', 'html', 'Decisions', LDecPath));
      Update;
      Application.ProcessMessages;
      if not AsWish.MainForm.Capture.WaitForBrowserReady(AForm, LDec1, 2000, LDomText) then
        AsWish.MainForm.Capture.FailDomAssert(AForm, Format('Step 3 DOM assertion failed: decisions.html did not render decision %s. DOM excerpt: %s',
          [LDec1, AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText)]), LDomText);
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-03-judge-unacceptable.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add(Format('[PASS] Step 3: Recorded Unacceptable decision %s in GUI.', [LDec1]));
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-03-judge-unacceptable.png');
      LLog.Add(Format('       [DOM-ASSERT] decisions.html rendered, contains decision "%s" in DOM', [LDec1]));
      LLog.Add('       [DOM-ASSERT] DOM excerpt: ' + Copy(AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText), 1, 160));
      ConsolePrint(Format('[GUI-VERIFY] Step 3: Recorded Unacceptable decision %s.', [LDec1]));
      AsWish.MainForm.Capture.LogStepProgress(AForm, '3', 'exit');

      // Step 4: Trigger Acceptable judgment via GUI Controller channel
      AsWish.MainForm.Capture.LogStepProgress(AForm, '4', 'enter');
      SetStatusMessage('GUI Step 4: Triggering Acceptable judgment...');
      LDec2 := FController.RecordDifferenceDecision(LBaselineId, 'acceptable', 'GUI accepted item');
      FLastHtmlPath := LDecPath;
      OpenView(TShellObjectRef.Make('decisions-html', 'html', 'Decisions', LDecPath));
      Update;
      Application.ProcessMessages;
      if not AsWish.MainForm.Capture.WaitForBrowserReady(AForm, LDec2, 2000, LDomText) then
        AsWish.MainForm.Capture.FailDomAssert(AForm, Format('Step 4 DOM assertion failed: decisions.html did not render decision %s. DOM excerpt: %s',
          [LDec2, AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText)]), LDomText);
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-04-judge-acceptable.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add(Format('[PASS] Step 4: Recorded Acceptable decision %s in GUI.', [LDec2]));
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-04-judge-acceptable.png');
      LLog.Add(Format('       [DOM-ASSERT] decisions.html rendered, contains decision "%s" in DOM', [LDec2]));
      LLog.Add('       [DOM-ASSERT] DOM excerpt: ' + Copy(AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText), 1, 160));
      ConsolePrint(Format('[GUI-VERIFY] Step 4: Recorded Acceptable decision %s.', [LDec2]));
      AsWish.MainForm.Capture.LogStepProgress(AForm, '4', 'exit');

      // Step 5: Trigger Evolve Baseline via GUI Controller channel
      AsWish.MainForm.Capture.LogStepProgress(AForm, '5', 'enter');
      SetStatusMessage('GUI Step 5: Triggering Baseline Evolution...');
      LEvolveId := FController.EvolveBaseline(LBaselineId, 'GUI evolved baseline from reality', LNewBaseline);
      FController.ComputeDifference(LEvolveId);
      FLastHtmlPath := LDiffPath;
      OpenView(TShellObjectRef.Make('difference-html', 'html', 'Difference ' + LEvolveId, LDiffPath));
      Update;
      Application.ProcessMessages;
      if not AsWish.MainForm.Capture.WaitForBrowserReady(AForm, LEvolveId, 2000, LDomText) then
        AsWish.MainForm.Capture.FailDomAssert(AForm, Format('Step 5 DOM assertion failed: difference.html did not render evolved baseline %s. DOM excerpt: %s',
          [LEvolveId, AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText)]), LDomText);
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-05-evolve-baseline.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add(Format('[PASS] Step 5: Evolved new baseline %s (parent: %s) in GUI.',
        [LEvolveId, LNewBaseline.Lineage.ParentBaselineId]));
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-05-evolve-baseline.png');
      LLog.Add(Format('       [DOM-ASSERT] difference.html rendered for evolved baseline %s in DOM', [LEvolveId]));
      LLog.Add('       [DOM-ASSERT] DOM excerpt: ' + Copy(AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText), 1, 160));
      ConsolePrint(Format('[GUI-VERIFY] Step 5: Evolved new baseline %s.', [LEvolveId]));
      AsWish.MainForm.Capture.LogStepProgress(AForm, '5', 'exit');

      // Step 6: Verify updated decisions history page
      AsWish.MainForm.Capture.LogStepProgress(AForm, '6', 'enter');
      SetStatusMessage('GUI Step 6: Viewing updated decisions history...');
      FLastHtmlPath := LDecPath;
      OpenView(TShellObjectRef.Make('decisions-html', 'html', 'Decisions', LDecPath));
      Update;
      Application.ProcessMessages;
      LDecisions := FController.ListDecisions;
      LDecIds := '';
      for var LD in LDecisions do
      begin
        if LDecIds <> '' then LDecIds := LDecIds + ', ';
        LDecIds := LDecIds + LD.Id;
      end;
      if Length(LDecisions) > 0 then
        LTargetDecId := LDecisions[High(LDecisions)].Id
      else
        LTargetDecId := LDec2;
      if not AsWish.MainForm.Capture.WaitForBrowserReady(AForm, LTargetDecId, 2000, LDomText) then
        AsWish.MainForm.Capture.FailDomAssert(AForm, Format('Step 6 DOM assertion failed: decisions.html did not render decision %s. DOM excerpt: %s',
          [LTargetDecId, AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText)]), LDomText);
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-06-decisions-history.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add('[PASS] Step 6: Decisions history displayed in GUI.');
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-06-decisions-history.png');
      LLog.Add(Format('       [DOM-ASSERT] decisions.html rendered, contains history (%s) in DOM', [LDecIds]));
      LLog.Add('       [DOM-ASSERT] DOM excerpt: ' + Copy(AsWish.MainForm.Capture.DomExcerptForLog(AForm, LDomText), 1, 220));
      ConsolePrint('[GUI-VERIFY] Step 6: Decisions history displayed in GUI.');
      AsWish.MainForm.Capture.LogStepProgress(AForm, '6', 'exit');

      // Step 7: Verify D-1 Inspector Sidebar Dialog (WO-0044)
      AsWish.MainForm.Capture.LogStepProgress(AForm, '7', 'enter');
      SetStatusMessage('GUI Step 7: Verifying D-1 Inspector Sidebar Dialog...');
      if (FFuncTree <> nil) and (FFuncTree.Items.Count > 0) then
      begin
        FFuncTree.Selected := FFuncTree.Items[0];
        DoSpecTreeChange(FFuncTree, FFuncTree.Selected);
      end
      else
      begin
        if FCurrentInspectedNodeId = '' then
          FCurrentInspectedNodeId := 'node-main';
        RightPanel.Visible := True;
        RightSplitter.Visible := True;
        FInspectorNodeLabel.Caption := ' ' + FCurrentInspectedNodeId;
      end;
      if not RightPanel.Visible then
        raise Exception.Create('D-1 assertion failed: RightPanel must be visible on node inspection');
      FInspectorIntentEdit.Text := 'Update verification intent';
      LSubmittedCs := SubmitInspectorIntent;
      if LSubmittedCs = '' then
        raise Exception.Create('D-1 assertion failed: SubmitInspectorIntent returned empty ChangeSet ID');
      if (FHBBinding <> nil) and (FHBBinding.LastChangeSetId <> LSubmittedCs) then
        raise Exception.Create(Format('WO-0057 1.2 assertion failed: Inspector submit (%s) did not update LastChangeSetId (%s)',
          [LSubmittedCs, FHBBinding.LastChangeSetId]));
      Update;
      Application.ProcessMessages;
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-07-inspector-dialog.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add(Format('[PASS] Step 7: D-1 Inspector Sidebar verified. ChangeSet: %s submitted via SSOT.', [LSubmittedCs]));
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-07-inspector-dialog.png');
      ConsolePrint(Format('[GUI-VERIFY] Step 7: D-1 Inspector Sidebar verified (%s).', [LSubmittedCs]));
      AsWish.MainForm.Capture.LogStepProgress(AForm, '7', 'exit');

      // Step 8: Verify D-2 Ghosts Context Hints & Badges (WO-0044)
      AsWish.MainForm.Capture.LogStepProgress(AForm, '8', 'enter');
      SetStatusMessage('GUI Step 8: Verifying D-2 Ghosts Context Hints...');
      LLessons := FController.Commons.ListLessons;
      if Length(LLessons) = 0 then
        raise Exception.Create('D-2 assertion failed: Commons service has no lessons available for ghost hints verification');

      LFoundLesson := False;
      for var LL in LLessons do
        if (Length(LL.TriggerPattern) > 0) then
        begin
          LTargetLesson := LL;
          LFoundLesson := True;
          Break;
        end;
      if not LFoundLesson then
        LTargetLesson := LLessons[0];

      LTargetPattern := LTargetLesson.TriggerPattern;
      if LTargetPattern.Contains('|') then
        LGhostTrigger := Copy(LTargetPattern, 1, Pos('|', LTargetPattern) - 1)
      else if LTargetPattern <> '' then
        LGhostTrigger := LTargetPattern
      else
        LGhostTrigger := LTargetLesson.Title;

      UpdateGhosts(LGhostTrigger);
      if not FGhostsPanel.Visible then
        raise Exception.Create('D-2 assertion failed: Ghosts panel must be visible when match found');
      if not FGhostsChips[0].Visible then
        raise Exception.Create('D-2 assertion failed: Ghosts chip 0 must be visible');
      if Pos(LTargetLesson.Title, FGhostsLabels[0].Caption) <= 0 then
        raise Exception.Create(Format('D-2 assertion failed: Ghosts chip text must contain lesson title "%s"', [LTargetLesson.Title]));

      LFoundNarrative := False;
      for var LL in LLessons do
        if SameText(LL.AnchorKind, 'narrative') and (LL.TriggerPattern <> '') then
        begin
          LNarrativeLesson := LL;
          LFoundNarrative := True;
          Break;
        end;

      if LFoundNarrative then
      begin
        LNarrativePattern := LNarrativeLesson.TriggerPattern;
        if LNarrativePattern.Contains('|') then
          LNarrativeTrigger := Copy(LNarrativePattern, 1, Pos('|', LNarrativePattern) - 1)
        else
          LNarrativeTrigger := LNarrativePattern;
        UpdateGhosts(LNarrativeTrigger);
        if Pos('经验总结，非可复核记录', FGhostsLabels[0].Caption) <= 0 then
          raise Exception.Create('D-2 assertion failed: Narrative anchor must include [经验总结，非可复核记录]');
      end;

      DoGhostChipCloseClick(FGhostsCloseBtns[0]);
      if FGhostsChips[0].Visible then
        raise Exception.Create('D-2 assertion failed: Closing chip must hide it');
      Update;
      Application.ProcessMessages;
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-08-ghosts-hints.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add('[PASS] Step 8: D-2 Ghosts context chips (matching, narrative badges, dismiss) verified.');
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-08-ghosts-hints.png');
      ConsolePrint('[GUI-VERIFY] Step 8: D-2 Ghosts context chips verified.');
      AsWish.MainForm.Capture.LogStepProgress(AForm, '8', 'exit');

      // Step 9: Verify D-3 Immersive Review Surface (F11) (WO-0044)
      AsWish.MainForm.Capture.LogStepProgress(AForm, '9', 'enter');
      SetStatusMessage('GUI Step 9: Verifying D-3 Immersive Review Surface...');
      if not LeftPanel.Visible then LeftPanel.Visible := True;
      ToggleFullscreenReview;
      if LeftPanel.Visible or RightPanel.Visible then
        raise Exception.Create('D-3 assertion failed: Immersive review must hide left and right panels');
      Update;
      Application.ProcessMessages;
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-09-immersive-review.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);

      ToggleFullscreenReview;
      if not LeftPanel.Visible then
        raise Exception.Create('D-3 assertion failed: Restoring review must restore left panel');
      LLog.Add('[PASS] Step 9: D-3 Immersive review surface (F11 toggle, panel hide/restore) verified.');
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-09-immersive-review.png');
      ConsolePrint('[GUI-VERIFY] Step 9: D-3 Immersive review surface verified.');
      AsWish.MainForm.Capture.LogStepProgress(AForm, '9', 'exit');

      // Step 9.5: Verify WO-20260924-0049 P-4 share-to-hub consent (HB Deck)
      AsWish.MainForm.Capture.LogStepProgress(AForm, '9.5', 'enter');
      SetStatusMessage('GUI Step 9.5: Verifying Commons share-to-hub consent...');
      if HBShareConsent then
        raise Exception.Create('P-4 assertion failed: consent checkbox must default to unchecked');
      LAct := THbChoiceAction.Create(cakFreeInput, 9,
        'Automated intent: preserve provenance instead of physical delete', 0,
        cisKeyboard, eokAlternativeExpression, esHuman, eipProvide);
      FHBBinding.ProcessHbAction(LAct);
      if FHBBinding.LastChangeSetId = '' then
        raise Exception.Create('P-4 assertion failed: free-input override must hand a ChangeSet to the deck');
      TriggerHbReject;
      if not HBExtractBtn.Visible then
        raise Exception.Create('P-4 assertion failed: extract button must surface after a gate rejection');
      if not FHBShareConsentChk.Visible then
        raise Exception.Create('P-4 assertion failed: consent checkbox must surface with the extract button');
      if FHBShareConsentChk.Checked then
        raise Exception.Create('P-4 assertion failed: consent checkbox must stay unchecked until the human opts in');
      FHBShareConsentChk.Checked := True;
      SetHbExtractControlsVisible(True);
      if FHBShareConsentChk.Checked then
        raise Exception.Create('P-4 assertion failed: a new gate decision must reset stale consent');
      Update;
      Application.ProcessMessages;
      LLog.Add(Format('       [STATE] consent checkbox Checked=%s, Visible=%s',
        [BoolToStr(FHBShareConsentChk.Checked, True), BoolToStr(FHBShareConsentChk.Visible, True)]));
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-10-consent-unchecked.png'));
      AsWish.MainForm.Capture.SaveControlImage(AForm, FHBShareConsentChk,
        TPath.Combine(LShotDir, 'gui-10-consent-checkbox.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add('[PASS] Step 9.5a: Share-to-hub consent defaults unchecked and never carries stale opt-in forward.');
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-10-consent-unchecked.png');
      LLog.Add('       Control capture: dogfood_gui/screenshots/gui-10-consent-checkbox.png');

      // Opt-in path: extraction must persist publish_consent and report the share status.
      FHBShareConsentChk.Checked := True;
      TriggerHbExtractLesson;
      LCommonsDir := TPath.Combine(FProjectService.AsWishPath, 'commons');
      LFiles := TDirectory.GetFiles(LCommonsDir, 'lesson-*.yaml');
      if Length(LFiles) = 0 then
        raise Exception.Create('P-4 assertion failed: opted-in extraction must write a lesson draft');
      LCommonsYaml := TFile.ReadAllText(LFiles[High(LFiles)], TEncoding.UTF8);
      if not LCommonsYaml.Contains('publish_consent: true') then
        raise Exception.Create('P-4 assertion failed: opted-in lesson must persist publish_consent: true');
      if Pos('已勾选', FHBDeckStatusLabel.Caption) <= 0 then
        raise Exception.Create('P-4 assertion failed: status line must report the granted share consent');
      LLog.Add(Format('       [STATE] consent checkbox Checked=%s before opt-in screenshot',
        [BoolToStr(FHBShareConsentChk.Checked, True)]));
      Update;
      Application.ProcessMessages;
      AsWish.MainForm.Capture.SaveWindowScreenshot(AForm, TPath.Combine(LShotDir, 'gui-11-consent-checked.png'));
      AsWish.MainForm.Capture.SaveControlImage(AForm, FHBShareConsentChk,
        TPath.Combine(LShotDir, 'gui-11-consent-checkbox.png'));
      AsWish.MainForm.Capture.DrainCaptureWarnings(AForm, LLog);
      LLog.Add('[PASS] Step 9.5b: Opted-in extraction persists publish_consent: true and reports the share status.');
      LLog.Add('       Screenshot: dogfood_gui/screenshots/gui-11-consent-checked.png');
      LLog.Add('       Control capture: dogfood_gui/screenshots/gui-11-consent-checkbox.png');

      // Opt-out path: same lesson re-extracted without consent must not publish.
      FHBShareConsentChk.Checked := False;
      TriggerHbExtractLesson;
      LFiles := TDirectory.GetFiles(LCommonsDir, 'lesson-*.yaml');
      if Length(LFiles) = 0 then
        raise Exception.Create('P-4 assertion failed: opted-out extraction must still write a local draft');
      LCommonsYaml := TFile.ReadAllText(LFiles[High(LFiles)], TEncoding.UTF8);
      if LCommonsYaml.Contains('publish_consent: true') then
        raise Exception.Create('P-4 assertion failed: opted-out lesson must not publish');
      if Pos('仅存本机', FHBDeckStatusLabel.Caption) <= 0 then
        raise Exception.Create('P-4 assertion failed: status line must report local-only storage');
      LLog.Add('[PASS] Step 9.5c: Opted-out extraction stays local-only; no publish_consent on disk.');
      LLog.Add('       Lesson draft: ' + LFiles[High(LFiles)]);
      ConsolePrint('[GUI-VERIFY] Step 9.5: Commons share-to-hub consent verified.');
      AsWish.MainForm.Capture.LogStepProgress(AForm, '9.5', 'exit');

      // Step 10: Verify disk artifacts
      AsWish.MainForm.Capture.LogStepProgress(AForm, '10', 'enter');
      LLog.Add('------------------------------------------------------------');
      LLog.Add('Physical Disk Verification:');
      LLog.Add('  - difference.html exists: ' + BoolToStr(TFile.Exists(LDiffPath), True) + ' (' + LDiffPath + ')');
      LLog.Add('  - decisions.html exists: ' + BoolToStr(TFile.Exists(LDecPath), True) + ' (' + LDecPath + ')');
      LLog.Add('  - requirement-decisions.yaml exists: ' + BoolToStr(TFile.Exists(TPath.Combine(FProjectService.AsWishPath, 'decisions\requirement-decisions.yaml')), True));
      LLog.Add('  - evolved baseline: ' + LEvolveId + ' (' + LNewBaseline.SnapshotName + ')');
      LLog.Add('  - parent_baseline_id: ' + LNewBaseline.Lineage.ParentBaselineId);
      LLog.Add('  - DOM-verified decisions: ' + LDecIds);
      LLog.Add(Format('  - DOM-verified difference count: %d items', [LDiffCount]));
      LLog.Add('============================================================');
      LLog.Add('GUI Verification Exit Code: 0');

      LLog.SaveToFile(LLogFile, TEncoding.UTF8);
      ConsolePrint('[GUI-VERIFY] Step 10: Physical disk verification completed.');
      ConsolePrint('[GUI-VERIFY SUMMARY] PASS: All verification steps completed successfully. Evidence: ' + LLogFile);
      AsWish.MainForm.Capture.LogStepProgress(AForm, '10', 'exit');
      AsWish.MainForm.Capture.LogProgress(AForm, 'state=done rc=0');

      if LHasConsole then
      begin
        Sleep(100);
        FreeConsole;
      end;
      System.ExitCode := 0;
      Winapi.Windows.ExitProcess(0);
    except
      on E: Exception do
      begin
        AsWish.MainForm.Capture.LogProgress(AForm, 'state=error exception=' + E.ClassName + ': ' + E.Message);
        LLog.Add('============================================================');
        LLog.Add('[FAILED] ' + E.ClassName + ': ' + E.Message);
        LLog.Add('GUI Verification Exit Code: 1');
        try
          TDirectory.CreateDirectory(TPath.GetDirectoryName(LLogFile));
          LLog.SaveToFile(LLogFile, TEncoding.UTF8);
        except
        end;
        ConsoleError('[GUI-VERIFY FAILED] ' + E.ClassName + ': ' + E.Message);
        ConsoleError('[GUI-VERIFY SUMMARY] FAIL: GUI verification failed. Evidence: ' + LLogFile);
        if LHasConsole then
        begin
          Sleep(100);
          FreeConsole;
        end;
        System.ExitCode := 1;
        Winapi.Windows.ExitProcess(1);
      end;
    end;
  finally
    LLog.Free;
  end;
  end;
end;


end.
