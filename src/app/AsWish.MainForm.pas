{ ============================================================================
  AsWish.MainForm
  ---------------------------------------------------------------------------
  Main form for AsWish - inherits TAsWishShellForm.
  Coordinates UI layout, tool panels and registers services, commands, providers.
  Zero external dependencies.
  ============================================================================ }

unit AsWish.MainForm;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Vcl.Forms,
  Vcl.ComCtrls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Vcl.Controls,
  Vcl.FileCtrl,
  Vcl.Buttons,
  Vcl.Shell.ShellCtrls,
  Vcl.Edge,
  AsWish.Shell.Form,
  AsWish.UI.Types,
  AsWish.UI.Intf,
  AsWish.Controller,
  AsWish.Services.Project,
  AsWish.Services.Scan,
  AsWish.Services.SpecStore,
  AsWish.Services.Render,
  AsWish.Services.TreeBuilder,
  AsWish.Services.Prompts,
  AsWish.Services.Decisions,
  AsWish.Services.LLM,
  AsWish.Services.Settings,
  AsWish.Version,
  AsWish.Models,
  AsWish.CommandLine,
  DeepBase.EHAI.Types,
  DeepBase.HB.Choice.Types,
  AsWish.Binding.HB;

type
  TAsWishMainForm = class(TAsWishShellForm)
  protected
    FController: TAsWishController;
    FProjectService: TAsWishProjectService;
    FScanService: TAsWishScanService;
    FSpecStore: TAsWishStoreService;
    FRender: TAsWishRenderService;
    FTreeBuilder: TAsWishTreeBuilder;
    FPrompts: TAsWishPromptService;
    FDecisions: TAsWishDecisionsService;
    FLLMService: TAsWishLLMService;
    FSettings: TAsWishSettingsService;

    // UI: Left panel tabs
    FLeftPages: TPageControl;
    FTabDirs: TTabSheet;
    FTabFunc: TTabSheet;
    FTabModule: TTabSheet;
    FTabView: TTabSheet;

    // Directory tab controls
    FDriveCombo: TComboBox;
    FBtnVisualize: TSpeedButton;
    FMruCombo: TComboBox;
    FShellTree: TShellTreeView;

    // Tree tabs
    FFuncTree: TTreeView;
    FModuleTree: TTreeView;
    FViewTree: TTreeView;

    // Lower panel memos
    FScanLogMemo: TMemo;
    FDocsMemo: TMemo;
    FScanEventToken: string;
    FCaptureDone: Boolean;
    FCaptureResult: HResult;
    FCaptureWarnings: TStringList;
    // Held between captures so a timed-out capture is never freed while the
    // WebView2 RPC thread may still be writing into it.
    FPendingStream: TMemoryStream;
    FLastHtmlPath: string;
    FProgressFile: string;
    FProgressFailCount: Integer;
    /// <summary>Generation token so a superseded OpenAndScanAsync result is
    ///  ignored when a newer project open has already started.</summary>
    FOpenScanGen: Integer;
    FActiveScanGen: Integer;
    FOpenScanActive: Boolean;
    FOpenScanThread: TThread;
    FPendingOpenPath: string;
    FPendingUpdateRecent: Boolean;
    FScanShutdown: Boolean;
    FShellTreeReady: Boolean;

    // HB Choice Deck UI & Binding
    FHBBinding: TAsWishHBBinding;
    FHBDeckPanel: TPanel;
    FHBDeckStatusLabel: TLabel;
    FHBDeckButtons: array[0..9] of TSpeedButton;
    FHBCommitBtn: TSpeedButton;
    FHBRejectBtn: TSpeedButton;
    FHBExtractBtn: TSpeedButton;
    FHBShareConsentChk: TCheckBox;
    FHBFullscreenBtn: TSpeedButton;
    FLastGateCsId: string;
    FLastGateRationale: string;

    // Dual Surface (WO-20260923-0044)
    // D-1: Inspector Sidebar Dialog
    FInspectorTopBar: TPanel;
    FInspectorTitleLabel: TLabel;
    FInspectorCloseBtn: TSpeedButton;
    FInspectorNodeLabel: TLabel;
    FInspectorPropsMemo: TMemo;
    FInspectorIntentPrompt: TLabel;
    FInspectorIntentEdit: TEdit;
    FInspectorSubmitBtn: TSpeedButton;
    FCurrentInspectedNodeId: string;

    // D-2: Ghosts context reveal chips
    FGhostsPanel: TPanel;
    FGhostsChips: array[0..2] of TPanel;
    FGhostsLabels: array[0..2] of TLabel;
    FGhostsCloseBtns: array[0..2] of TSpeedButton;

    // D-3: Immersive review surface (F11)
    FIsFullscreenReview: Boolean;
    FSavedLeftVisible: Boolean;
    FSavedRightVisible: Boolean;

    procedure BuildHBDeckUI;
    procedure BuildInspectorPanelUI;
    procedure BuildGhostsUI;
    procedure DoInspectorCloseClick(Sender: TObject);
    procedure DoInspectorSubmitClick(Sender: TObject);
    procedure DoInspectorIntentKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    function SubmitInspectorIntent: string;
    procedure DoGhostChipCloseClick(Sender: TObject);
    procedure UpdateGhosts(const AText: string; const ANodes: TArray<string> = nil);
    procedure ClearGhosts;
    procedure ToggleFullscreenReview;

    procedure DoFormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure DoHbButtonClick(Sender: TObject);
    procedure TriggerHbCandidate(AIndex: Integer);
    procedure TriggerHbRegenerate;
    procedure TriggerHbOverride;
    procedure TriggerHbBack;
    procedure TriggerHbCommit;
    procedure TriggerHbReject;
    procedure TriggerHbExtractLesson;
    procedure UpdateHbDeckStatus(const AMsg: string);
    procedure SetHbExtractControlsVisible(const AVisible: Boolean);
    function GetHBShareConsent: Boolean;
    function DomExcerptForLog(const ARaw: string): string;
    function FormatDomDiagnostic(const ARaw: string): string;
    procedure FailDomAssert(const AMessage, ADomText: string);

    procedure DrainCaptureWarnings(const ALog: TStringList);
    procedure AddCaptureWarning(const AMsg: string);
    procedure LogProgress(const ADetail: string);
    procedure LogStepProgress(const AStep, AState: string);

    procedure HandleScanEvent(const AEvent: TDeepShellEvent);
    procedure PopulateTreeFromSpec(ATree: TTreeView; ANodes: TList<TSpecNode>);
    procedure PopulateDocsPanel;
    procedure DoSpecTreeChange(Sender: TObject; Node: TTreeNode);
    procedure BuildLeftPanelUI;
    procedure PopulateMruCombo;
    procedure DoDriveChange(Sender: TObject);
    procedure DoShellTreeChange(Sender: TObject; Node: TTreeNode);
    procedure DoBtnVisualizeClick(Sender: TObject);
    procedure DoMruSelect(Sender: TObject);
    procedure EnsureShellTreeReady;
    procedure StartPendingOpenScan;
    procedure BrowserCapturePreviewCompleted(Sender: TCustomEdgeBrowser; AResult: HResult);
    function WaitForBrowserReady(const AExpectedSnippet: string; ATimeoutMs: Integer; out ADomText: string): Boolean;
    function WaitForWebViewReady(ATimeoutMs: Integer = 3000): Boolean;
    procedure OpenView(const ARef: TShellObjectRef);
    procedure SaveWindowScreenshot(const AFilePath: string);
    procedure SaveControlImage(AControl: TWinControl; const AFilePath: string);
    function CaptureControlBitmap(AControl: TWinControl; ABmp: Vcl.Graphics.TBitmap): Boolean;
    function CaptureBrowserToStream(ABrowser: TEdgeBrowser; AStream: TMemoryStream): Boolean;
    procedure RunGuiVerification(const AProjectPath: string);
  protected
    procedure InitializeShell; override;
    procedure RegisterServices; override;
    procedure RegisterCommands; override;
    procedure RegisterProviders; override;
    procedure AfterShellShown; override;
    procedure ShutdownShell; override;
  public
    procedure OpenAndScanAsync(const APath: string; AUpdateRecent: Boolean = True);
    property Controller: TAsWishController read FController;
    property HBBinding: TAsWishHBBinding read FHBBinding;
    property HBExtractBtn: TSpeedButton read FHBExtractBtn;
    // WO-20260924-0049 P-4: read-only view of the share-to-hub checkbox so
    // automation can assert the default-unchecked invariant.
    property HBShareConsent: Boolean read GetHBShareConsent;
    property LastGateCsId: string read FLastGateCsId;
    property InspectorIntentEdit: TEdit read FInspectorIntentEdit;
    property InspectorNodeLabel: TLabel read FInspectorNodeLabel;
    property GhostsPanel: TPanel read FGhostsPanel;
    property IsFullscreenReview: Boolean read FIsFullscreenReview;
    procedure TriggerExtractLesson;
    function PerformInspectorSubmit(const ANodeId, AText: string): string;
  end;

var
  AsWishMainForm: TAsWishMainForm;

implementation

uses
  System.IOUtils,
  Winapi.Windows,
  Winapi.Messages,
  Winapi.ShellAPI,
  AsWish.Commands,
  AsWish.Providers,
  AsWish.Localization,
  AsWish.Services.Storage,
  AsWish.SettingsProvider,
  AsWish.AutoFix,
  AsWish.Logger,
  AsWish.Config,
  Vcl.Imaging.pngimage,
  Vcl.Dialogs,
  AsWish.MainForm.HBDeck,
  AsWish.MainForm.Inspector,
  AsWish.MainForm.Ghosts,
  AsWish.MainForm.Capture;

{ Status adapter }

type
  TShellStatusManagerImpl = class(TInterfacedObject, IShellStatusManager)
  private
    FForm: TAsWishMainForm;
    FEntries: TList<TShellStatusEntry>;
  public
    constructor Create(AForm: TAsWishMainForm);
    destructor Destroy; override;
    procedure Info(const ASource, AMessage: string);
    procedure Warning(const ASource, AMessage: string);
    procedure LogError(const ASource, AMessage, ADetail: string);
    procedure ShellError(const ASource, AMessage, ADetail: string);
    procedure Progress(const ATaskId, ASource: string; APercent: Integer; const AMessage: string);
    procedure TaskStart(const ATaskId, ASource, AMessage: string);
    procedure TaskFinish(const ATaskId, AMessage: string);
    procedure Diagnostic(const ASource, AMessage: string);
    function GetEntries: TArray<TShellStatusEntry>;
    procedure ClearEntries;
    procedure SetSanitizer(ASanitizer: TShellStatusSanitizer);
  end;

constructor TShellStatusManagerImpl.Create(AForm: TAsWishMainForm);
begin
  inherited Create;
  FForm := AForm;
  FEntries := TList<TShellStatusEntry>.Create;
end;

destructor TShellStatusManagerImpl.Destroy;
begin
  FEntries.Free;
  inherited;
end;

procedure TShellStatusManagerImpl.Info(const ASource, AMessage: string);
begin
  if FForm <> nil then
    FForm.SetStatusMessage(AMessage);
  Logger.Info(AMessage, ASource);
end;

procedure TShellStatusManagerImpl.Warning(const ASource, AMessage: string);
begin
  if FForm <> nil then
    FForm.SetStatusMessage('Warning: ' + AMessage);
  Logger.Warn(AMessage, ASource);
end;

procedure TShellStatusManagerImpl.LogError(const ASource, AMessage, ADetail: string);
begin
  if FForm <> nil then
    FForm.SetStatusMessage('Error: ' + AMessage);
  Logger.Error(AMessage + ' ' + ADetail, ASource);
end;

procedure TShellStatusManagerImpl.ShellError(const ASource, AMessage, ADetail: string);
begin
  LogError(ASource, AMessage, ADetail);
end;

procedure TShellStatusManagerImpl.Progress(const ATaskId, ASource: string;
  APercent: Integer; const AMessage: string);
begin
  if FForm <> nil then
    FForm.SetStatusMessage(Format('[%d%%] %s', [APercent, AMessage]));
end;

procedure TShellStatusManagerImpl.TaskStart(const ATaskId, ASource, AMessage: string);
begin
  Info(ASource, AMessage);
end;

procedure TShellStatusManagerImpl.TaskFinish(const ATaskId, AMessage: string);
begin
  Info('Task', AMessage);
end;

procedure TShellStatusManagerImpl.Diagnostic(const ASource, AMessage: string);
begin
  Logger.Debug(AMessage, ASource);
end;

function TShellStatusManagerImpl.GetEntries: TArray<TShellStatusEntry>;
begin
  Result := FEntries.ToArray;
end;

procedure TShellStatusManagerImpl.ClearEntries;
begin
  FEntries.Clear;
end;

procedure TShellStatusManagerImpl.SetSanitizer(ASanitizer: TShellStatusSanitizer);
begin
end;

{ TAsWishMainForm }

procedure TAsWishMainForm.InitializeShell;

  procedure CleanupCreatedServices;
  begin
    FreeAndNil(FProjectService);
    FreeAndNil(FScanService);
    FreeAndNil(FSpecStore);
    FreeAndNil(FRender);
    FreeAndNil(FTreeBuilder);
    FreeAndNil(FPrompts);
    FreeAndNil(FDecisions);
    FreeAndNil(FSettings);
    FreeAndNil(FLLMService);
  end;

begin
  inherited InitializeShell;
  Caption := ASWISH_BANNER;
  KeyPreview := True;
  OnKeyDown := DoFormKeyDown;

  FProjectService := nil;
  FScanService := nil;
  FSpecStore := nil;
  FRender := nil;
  FTreeBuilder := nil;
  FPrompts := nil;
  FDecisions := nil;
  FSettings := nil;
  FLLMService := nil;

  try
    FProjectService := TAsWishProjectService.Create;
    FScanService := TAsWishScanService.Create;
    FSpecStore := TAsWishStoreService.Create;
    FRender := TAsWishRenderService.Create;
    FTreeBuilder := TAsWishTreeBuilder.Create;
    FPrompts := TAsWishPromptService.Create;
    FDecisions := TAsWishDecisionsService.Create;
    FSettings := TAsWishSettingsService.Create;
    FLLMService := TAsWishLLMService.Create('Default');
  except
    CleanupCreatedServices;
    raise;
  end;
end;

procedure TAsWishMainForm.RegisterServices;
var
  LStatus: IShellStatusManager;
begin
  inherited RegisterServices;

  Services.RegisterService('aswish.project', FProjectService);
  Services.RegisterService('aswish.scan', FScanService);
  Services.RegisterService('aswish.specstore', FSpecStore);
  Services.RegisterService('aswish.render', FRender);
  Services.RegisterService('aswish.treebuilder', FTreeBuilder);
  Services.RegisterService('aswish.prompts', FPrompts);
  Services.RegisterService('aswish.decisions', FDecisions);
  Services.RegisterService('aswish.llm', FLLMService);
  Services.RegisterService('aswish.settings', FSettings);

  LStatus := TShellStatusManagerImpl.Create(Self);

  FController := TAsWishController.Create(
    FProjectService, FScanService, FSpecStore, FRender, FTreeBuilder,
    FPrompts, FDecisions, FLLMService, FSettings,
    LStatus, Context, Bus);

  FHBBinding := TAsWishHBBinding.Create(FController);

  Logger.Info('AsWish startup completed, locale=' + AsWishDetectLocale, 'AsWish');
end;

procedure TAsWishMainForm.RegisterCommands;
begin
  inherited RegisterCommands;
  AsWish.Commands.RegisterAllCommands(Commands, Self);
end;

procedure TAsWishMainForm.RegisterProviders;
begin
  inherited RegisterProviders;
  AsWish.Providers.RegisterAllProviders(Self, FProjectService,
    FScanService, FTreeBuilder, FController, FHBBinding);
  RegisterSettingsPage(TAsWishSettingsProvider.Create);
  if (CurrentMainControl <> nil) and (CurrentMainControl is TCustomEdgeBrowser) then
    TCustomEdgeBrowser(CurrentMainControl).CreateWebView;
end;

procedure TAsWishMainForm.AfterShellShown;
var
  LOpenDir: string;
  LIsGuiVerify: Boolean;
  LArgs: TArray<string>;
  LParsed: TAsWishParsedArgs;
  I: Integer;
begin
  inherited AfterShellShown;

  BuildLeftPanelUI;
  BuildInspectorPanelUI;
  BuildGhostsUI;
  BuildHBDeckUI;

  TAsWishAutoFix.SendHealthSignal('startup', 1);
  TAsWishAutoFix.RegisterScenario('smoke', procedure
  begin
  end);

  SetStatusMessage(ShellText('aswish.status.ready',
    'AsWish ready. Open a project folder to begin.'));

  SetLength(LArgs, ParamCount);
  for I := 1 to ParamCount do
    LArgs[I - 1] := ParamStr(I);
  LParsed := TAsWishCommandLine.ParseGui(LArgs);

  LOpenDir := LParsed.ProjectDir;
  LIsGuiVerify := LParsed.IsGuiVerify;

  if LIsGuiVerify and (LOpenDir <> '') then
  begin
    RunGuiVerification(LOpenDir);
    Exit;
  end;

  // Session restore
  try
    if (LOpenDir = '') then
    begin
      var LRestore := GetConfigBool('aswish.session.restore', True);
      if LRestore and (Recent <> nil) and (not FController.IsProjectOpen) then
      begin
        var LItems := Recent.GetRecentProjects;
        for var LItem in LItems do
          if (not LItem.Invalid) and TDirectory.Exists(LItem.Path) then
          begin
            LOpenDir := LItem.Path;
            Break;
          end;
      end;
    end;

    if (LOpenDir <> '') and (not FController.IsProjectOpen) then
    begin
      // Defer until after first paint - never block DoShow/AfterShellShown.
      var LDir := LOpenDir;
      TThread.ForceQueue(nil,
        procedure
        begin
          if (Self = nil) or (not HandleAllocated) then Exit;
          OpenAndScanAsync(LDir, True);
        end);
    end;
  except
    on E: Exception do
      Logger.Error('Project open failed: ' + E.Message, 'AsWish');
  end;
end;



procedure TAsWishMainForm.OpenAndScanAsync(const APath: string; AUpdateRecent: Boolean);
begin
  if (APath = '') or FScanShutdown then
    Exit;

  // Serial queue: bump gen + record latest path; at most one worker touches FController.
  Inc(FOpenScanGen);
  FPendingOpenPath := APath;
  FPendingUpdateRecent := AUpdateRecent;
  SetStatusMessage('Opening project: ' + APath);
  if FBtnVisualize <> nil then
    FBtnVisualize.Enabled := False;
  if not FOpenScanActive then
    StartPendingOpenScan;
end;

procedure TAsWishMainForm.StartPendingOpenScan;
var
  LPath: string;
  LUpdateRecent: Boolean;
  LGen: Integer;
  LForm: TAsWishMainForm;
  LThread: TThread;
begin
  if FScanShutdown or FOpenScanActive or (FPendingOpenPath = '') or (FController = nil) then
    Exit;

  LPath := FPendingOpenPath;
  LUpdateRecent := FPendingUpdateRecent;
  FPendingOpenPath := '';
  LGen := FOpenScanGen;
  FActiveScanGen := LGen;
  FOpenScanActive := True;
  LForm := Self;

  LThread := TThread.CreateAnonymousThread(
    procedure
    var
      LErr: string;
      LFailed: Boolean;
    begin
      LErr := '';
      LFailed := False;
      try
        if (LForm <> nil) and (LForm.FController <> nil) and (not LForm.FScanShutdown) then
          LForm.FController.OpenAndScan(LPath)
        else
          LFailed := True;
        if (LForm <> nil) and LForm.FController.ScanFailed then
          LFailed := True;
      except
        on E: Exception do
          LErr := E.Message;
      end;

      TThread.ForceQueue(nil,
        procedure
        begin
          if LForm = nil then
            Exit;

          if LForm.FOpenScanThread <> nil then
          begin
            LForm.FOpenScanThread.WaitFor;
            FreeAndNil(LForm.FOpenScanThread);
          end;
          LForm.FOpenScanActive := False;

          if LForm.FScanShutdown or (not LForm.HandleAllocated) then
            Exit;

          if LGen = LForm.FOpenScanGen then
          begin
            if LErr <> '' then
            begin
              Logger.Error('Project open failed: ' + LErr, 'AsWish');
              LForm.SetStatusMessage('Open failed: ' + LErr);
              if LForm.FBtnVisualize <> nil then
                LForm.FBtnVisualize.Enabled := True;
            end
            else if LFailed then
            begin
              LForm.SetStatusMessage('Scan failed for: ' + LPath);
              if LForm.FBtnVisualize <> nil then
                LForm.FBtnVisualize.Enabled := True;
            end
            else
            begin
              if LUpdateRecent and (LForm.Recent <> nil) then
              begin
                LForm.Recent.AddRecentProject(LPath, LPath,
                  ExtractFileName(ExcludeTrailingPathDelimiter(LPath)), '');
                LForm.PopulateMruCombo;
              end;
              LForm.SetStatusMessage('Opened: ' + LPath);
            end;
          end;

          // Drain serial queue: start newest pending open if any.
          if (not LForm.FScanShutdown) and (LForm.FPendingOpenPath <> '') then
            LForm.StartPendingOpenScan;
        end);
    end);
  LThread.FreeOnTerminate := False;
  FOpenScanThread := LThread;
  LThread.Start;
end;

procedure TAsWishMainForm.EnsureShellTreeReady;
begin
  if FShellTreeReady or (FTabDirs = nil) then
    Exit;
  // Create only after first paint / first Directory interaction - never during
  // BuildLeftPanelUI, which would sync-enumerate rfDesktop and stall cold start.
  if FShellTree = nil then
  begin
    FShellTree := TShellTreeView.Create(FTabDirs);
    FShellTree.Parent := FTabDirs;
    FShellTree.Align := alClient;
    FShellTree.OnChange := DoShellTreeChange;
  end;
  try
    if (FDriveCombo <> nil) and (FDriveCombo.ItemIndex >= 0) then
      FShellTree.Root := FDriveCombo.Text;
  except
  end;
  FShellTreeReady := True;
end;

procedure TAsWishMainForm.BuildLeftPanelUI;
var
  LTopBar: TPanel;
  LDrives: TArray<string>;
  LIdx: Integer;
begin
  if LeftPanel = nil then Exit;

  // Create PageControl in LeftPanel
  FLeftPages := TPageControl.Create(Self);
  FLeftPages.Parent := LeftPanel;
  FLeftPages.Align := alClient;

  // Tab 1: Directory
  FTabDirs := TTabSheet.Create(FLeftPages);
  FTabDirs.PageControl := FLeftPages;
  FTabDirs.Caption := ShellText('aswish.tab.dirs', 'Directory');

  LTopBar := TPanel.Create(FTabDirs);
  LTopBar.Parent := FTabDirs;
  LTopBar.Align := alTop;
  LTopBar.Height := 28;
  LTopBar.BevelOuter := bvNone;

  FDriveCombo := TComboBox.Create(LTopBar);
  FDriveCombo.Parent := LTopBar;
  FDriveCombo.Align := alLeft;
  FDriveCombo.Width := 60;
  FDriveCombo.Style := csDropDownList;
  FDriveCombo.OnChange := DoDriveChange;

  FBtnVisualize := TSpeedButton.Create(LTopBar);
  FBtnVisualize.Parent := LTopBar;
  FBtnVisualize.Align := alRight;
  FBtnVisualize.Width := 70;
  FBtnVisualize.Caption := ShellText('aswish.btn.visualize', 'Visualize');
  FBtnVisualize.OnClick := DoBtnVisualizeClick;

  FMruCombo := TComboBox.Create(FTabDirs);
  FMruCombo.Parent := FTabDirs;
  FMruCombo.Align := alTop;
  FMruCombo.Style := csDropDownList;
  FMruCombo.TextHint := ShellText('aswish.mru.hint', 'Recent projects...');
  FMruCombo.OnChange := DoMruSelect;

  // Defer TShellTreeView.Create entirely - Create+Parent sync-enumerates rfDesktop.
  FShellTree := nil;
  FShellTreeReady := False;

  LDrives := TDirectory.GetLogicalDrives;
  for var LD in LDrives do
    FDriveCombo.Items.Add(LD);
  LIdx := FDriveCombo.Items.IndexOf('C:\');
  if LIdx >= 0 then FDriveCombo.ItemIndex := LIdx else FDriveCombo.ItemIndex := 0;

  TThread.ForceQueue(nil,
    procedure
    begin
      if (Self = nil) or (not HandleAllocated) or FScanShutdown then
        Exit;
      EnsureShellTreeReady;
    end);

  // Tab 2: Function Tree
  FTabFunc := TTabSheet.Create(FLeftPages);
  FTabFunc.PageControl := FLeftPages;
  FTabFunc.Caption := ShellText('aswish.tab.func', 'Functions');
  FFuncTree := TTreeView.Create(FTabFunc);
  FFuncTree.Parent := FTabFunc;
  FFuncTree.Align := alClient;
  FFuncTree.ReadOnly := True;

  // Tab 3: Module Tree
  FTabModule := TTabSheet.Create(FLeftPages);
  FTabModule.PageControl := FLeftPages;
  FTabModule.Caption := ShellText('aswish.tab.module', 'Modules');
  FModuleTree := TTreeView.Create(FTabModule);
  FModuleTree.Parent := FTabModule;
  FModuleTree.Align := alClient;
  FModuleTree.ReadOnly := True;

  // Tab 4: View Tree
  FTabView := TTabSheet.Create(FLeftPages);
  FTabView.PageControl := FLeftPages;
  FTabView.Caption := ShellText('aswish.tab.view', 'Views');
  FViewTree := TTreeView.Create(FTabView);
  FViewTree.Parent := FTabView;
  FViewTree.Align := alClient;
  FViewTree.ReadOnly := True;

  PopulateMruCombo;

  // Bottom panel memos
  if BottomPanel <> nil then
  begin
    FScanLogMemo := TMemo.Create(Self);
    FScanLogMemo.Parent := BottomPanel;
    FScanLogMemo.Align := alLeft;
    FScanLogMemo.Width := 450;
    FScanLogMemo.ReadOnly := True;
    FScanLogMemo.ScrollBars := ssVertical;
    FScanLogMemo.Font.Size := 8;
    FScanLogMemo.Color := clBtnFace;
    FScanLogMemo.Lines.Add('(scan log)');

    FDocsMemo := TMemo.Create(Self);
    FDocsMemo.Parent := BottomPanel;
    FDocsMemo.Align := alClient;
    FDocsMemo.ReadOnly := True;
    FDocsMemo.ScrollBars := ssVertical;
    FDocsMemo.Font.Size := 8;
    FDocsMemo.Color := clBtnFace;
    FDocsMemo.Lines.Add('(docs summary)');
  end;

  if Bus <> nil then
    FScanEventToken := Bus.Subscribe(sekProjectOpened, HandleScanEvent);
end;

procedure TAsWishMainForm.PopulateMruCombo;
var
  LItems: TArray<TShellRecentItem>;
begin
  FMruCombo.Items.Clear;
  if Recent = nil then Exit;
  LItems := Recent.GetRecentProjects;
  for var LItem in LItems do
    FMruCombo.Items.Add(LItem.DisplayName);
  if FMruCombo.Items.Count > 0 then
    FMruCombo.ItemIndex := 0;
end;

procedure TAsWishMainForm.DoMruSelect(Sender: TObject);
var
  LItems: TArray<TShellRecentItem>;
  LPath: string;
begin
  if (FMruCombo.ItemIndex < 0) or (Recent = nil) then Exit;
  LItems := Recent.GetRecentProjects;
  if FMruCombo.ItemIndex > High(LItems) then Exit;
  LPath := LItems[FMruCombo.ItemIndex].ItemKey;
  if TDirectory.Exists(LPath) then
  begin
    EnsureShellTreeReady;
    try
      if FShellTree <> nil then
        FShellTree.Path := LPath;
    except
    end;
    OpenAndScanAsync(LPath, True);
  end;
end;

procedure TAsWishMainForm.DoDriveChange(Sender: TObject);
begin
  EnsureShellTreeReady;
  if (FDriveCombo.ItemIndex >= 0) and (FShellTree <> nil) then
  begin
    try
      FShellTree.Root := FDriveCombo.Text;
    except
    end;
  end;
end;

procedure TAsWishMainForm.DoShellTreeChange(Sender: TObject; Node: TTreeNode);
begin
  if (Node = nil) or (FShellTree = nil) then Exit;
  FBtnVisualize.Enabled := TDirectory.Exists(FShellTree.Path);
end;

procedure TAsWishMainForm.DoBtnVisualizeClick(Sender: TObject);
var
  LPath: string;
begin
  EnsureShellTreeReady;
  if FShellTree = nil then Exit;
  if FShellTree.Selected = nil then Exit;

  LPath := FShellTree.Path;
  if (LPath = '') or (not TDirectory.Exists(LPath)) then
  begin
    SetStatusMessage('Please select a folder in the directory tree.');
    Exit;
  end;

  OpenAndScanAsync(LPath, True);
  FBtnVisualize.Enabled := False;
end;

procedure TAsWishMainForm.ShutdownShell;
begin
  // Cancel pending opens and wait for the active worker before freeing services.
  FScanShutdown := True;
  Inc(FOpenScanGen);
  FPendingOpenPath := '';
  if FOpenScanThread <> nil then
  begin
    // Worker only ForceQueues UI (never Synchronize), so WaitFor cannot deadlock.
    FOpenScanThread.WaitFor;
    FreeAndNil(FOpenScanThread);
  end;
  FOpenScanActive := False;

  if (FScanEventToken <> '') and (Bus <> nil) then
  begin
    Bus.Unsubscribe(FScanEventToken);
    FScanEventToken := '';
  end;
  FreeAndNil(FHBBinding);
  FreeAndNil(FController);
  FreeAndNil(FProjectService);
  FreeAndNil(FScanService);
  FreeAndNil(FSpecStore);
  FreeAndNil(FRender);
  FreeAndNil(FTreeBuilder);
  FreeAndNil(FPrompts);
  FreeAndNil(FDecisions);
  FreeAndNil(FSettings);
  FreeAndNil(FLLMService);
  FreeAndNil(FCaptureWarnings);
  FreeAndNil(FPendingStream);
  inherited ShutdownShell;
end;

procedure TAsWishMainForm.HandleScanEvent(const AEvent: TDeepShellEvent);
var
  LHtmlPath: string;
begin
  if FScanShutdown or (not HandleAllocated) then
    Exit;
  // Drop UI refresh from a superseded scan generation.
  if FActiveScanGen <> FOpenScanGen then
    Exit;
  if (FTreeBuilder = nil) or (FScanService = nil) or (FController = nil) then
    Exit;

  PopulateTreeFromSpec(FFuncTree, FTreeBuilder.FunctionNodes);
  PopulateTreeFromSpec(FModuleTree, FTreeBuilder.ModuleNodes);
  PopulateTreeFromSpec(FViewTree, FTreeBuilder.ViewNodes);
  PopulateDocsPanel;

  if FScanLogMemo <> nil then
  begin
    FScanLogMemo.Lines.BeginUpdate;
    try
      FScanLogMemo.Lines.Clear;
      if FController.IsProjectOpen then
      begin
        FScanLogMemo.Lines.Add('Project: ' + FProjectService.ProjectPath);
        FScanLogMemo.Lines.Add(Format(
          'Scan: %d files (docs %d, code %d, ui %d, config %d, ai_rules %d)',
          [FScanService.TotalFiles,
           FScanService.CategoryCount(fcDocuments),
           FScanService.CategoryCount(fcCode),
           FScanService.CategoryCount(fcUI),
           FScanService.CategoryCount(fcConfig),
           FScanService.CategoryCount(fcAiRules)]));
        FScanLogMemo.Lines.Add(Format(
          'Trees: function %d / module %d / view %d / data %d',
          [FTreeBuilder.FunctionNodes.Count, FTreeBuilder.ModuleNodes.Count,
           FTreeBuilder.ViewNodes.Count, FTreeBuilder.DataNodes.Count]));
        FScanLogMemo.Lines.Add('Type: ' + FProjectService.ProjectType);
      end
      else
        FScanLogMemo.Lines.Add('(no project)');
    finally
      FScanLogMemo.Lines.EndUpdate;
    end;
  end;

  FBtnVisualize.Enabled := True;

  Logger.Info(Format(
    'Scan complete: %d files | func %d / mod %d / view %d / data %d | %s',
    [FScanService.TotalFiles, FTreeBuilder.FunctionNodes.Count,
     FTreeBuilder.ModuleNodes.Count, FTreeBuilder.ViewNodes.Count,
     FTreeBuilder.DataNodes.Count, FProjectService.ProjectType]),
    'AsWish.Scan');

  if FController.IsProjectOpen then
  begin
    LHtmlPath := TPath.Combine(FProjectService.AsWishPath, 'html\index.html');
    if TFile.Exists(LHtmlPath) then
      OpenView(TShellObjectRef.Make('index-html', 'html', '', LHtmlPath));
  end;
end;

procedure TAsWishMainForm.OpenView(const ARef: TShellObjectRef);
var
  LTarget, LUrl: string;
begin
  if Context <> nil then
    Context.SetObject(ARef);

  if (CurrentMainControl <> nil) and (CurrentMainControl is TEdgeBrowser) then
  begin
    LTarget := '';
    if TFile.Exists(ARef.DisplayName) then
      LTarget := ARef.DisplayName
    else if TFile.Exists(ARef.ProviderId) then
      LTarget := ARef.ProviderId
    else if ARef.DisplayName.StartsWith('http://') or ARef.DisplayName.StartsWith('https://') or ARef.DisplayName.StartsWith('file://') then
      LUrl := ARef.DisplayName;

    if LTarget <> '' then
    begin
      LTarget := TPath.GetFullPath(LTarget);
      FLastHtmlPath := LTarget;
      LUrl := 'file:///' + LTarget.Replace('\', '/');
    end;

    if LUrl <> '' then
      TEdgeBrowser(CurrentMainControl).Navigate(LUrl);
  end;
end;

procedure TAsWishMainForm.DoSpecTreeChange(Sender: TObject; Node: TTreeNode);
var
  LList: TList<TSpecNode>;
  LIdx: Integer;
  LNode: TSpecNode;
begin
  if (Node = nil) or (FProjectService = nil) or (not FProjectService.IsOpen) then
    Exit;
  LList := nil;
  if Sender = FFuncTree then
    LList := FTreeBuilder.FunctionNodes
  else if Sender = FModuleTree then
    LList := FTreeBuilder.ModuleNodes
  else if Sender = FViewTree then
    LList := FTreeBuilder.ViewNodes;
  if LList = nil then Exit;

  LIdx := Integer(Node.Data);
  if (LIdx < 0) or (LIdx >= LList.Count) then Exit;

  try
    LNode := LList[LIdx];
    FRender.RenderNodeDetail(LNode);
    OpenView(TShellObjectRef.Make('node-detail', 'html', LNode.Title,
      TPath.Combine(FProjectService.AsWishPath, 'html\node-detail.html')));

    // WO-0044 D-1 & D-2: Populate Inspector Sidebar and Reveal Ghosts
    FCurrentInspectedNodeId := LNode.Id;
    if RightPanel <> nil then
      RightPanel.Visible := True;
    if RightSplitter <> nil then
      RightSplitter.Visible := True;
    if FInspectorNodeLabel <> nil then
      FInspectorNodeLabel.Caption := ' ' + LNode.Id;
    if FInspectorPropsMemo <> nil then
    begin
      FInspectorPropsMemo.Lines.Clear;
      FInspectorPropsMemo.Lines.Add('Title: ' + LNode.Title);
      FInspectorPropsMemo.Lines.Add('Kind: ' + LNode.Kind);
      FInspectorPropsMemo.Lines.Add('Tree: ' + TSpecEnums.TreeTypeToStr(LNode.Tree));
      FInspectorPropsMemo.Lines.Add('Status: ' + TSpecEnums.NodeStatusToStr(LNode.Status));
      FInspectorPropsMemo.Lines.Add('Summary: ' + LNode.Summary);
    end;
    UpdateGhosts(LNode.Id);
  except
    on E: Exception do
      Logger.Error('Node detail render failed: ' + E.Message, 'AsWish');
  end;
end;

procedure TAsWishMainForm.PopulateTreeFromSpec(ATree: TTreeView;
  ANodes: TList<TSpecNode>);

  procedure AddNodes(const AParentId: string; AParentNode: TTreeNode);
  var
    LNode: TTreeNode;
    I: Integer;
  begin
    for I := 0 to ANodes.Count - 1 do
    begin
      if ANodes[I].ParentId = AParentId then
      begin
        LNode := ATree.Items.AddChild(AParentNode, ANodes[I].Title);
        LNode.Data := Pointer(I);
        AddNodes(ANodes[I].Id, LNode);
      end;
    end;
  end;

begin
  if (ATree = nil) or (ANodes = nil) then Exit;
  ATree.OnChange := DoSpecTreeChange;
  ATree.Items.BeginUpdate;
  try
    ATree.Items.Clear;
    AddNodes('', nil);
    ATree.FullExpand;
  finally
    ATree.Items.EndUpdate;
  end;
end;

procedure TAsWishMainForm.PopulateDocsPanel;
var
  LDocs: TArray<string>;
begin
  if FDocsMemo = nil then Exit;
  FDocsMemo.Lines.BeginUpdate;
  try
    FDocsMemo.Lines.Clear;
    if FController = nil then Exit;
    LDocs := FController.DocsFiles;
    if Length(LDocs) = 0 then
    begin
      FDocsMemo.Lines.Add('(no docs found)');
      Exit;
    end;
    FDocsMemo.Lines.Add(Format('Documents (%d):', [Length(LDocs)]));
    for var LDoc in LDocs do
      FDocsMemo.Lines.Add('  ' + ExtractFileName(LDoc));
  finally
    FDocsMemo.Lines.EndUpdate;
  end;
end;


procedure TAsWishMainForm.BuildHBDeckUI;
begin
  AsWish.MainForm.HBDeck.BuildHBDeckUI(Self);
end;

procedure TAsWishMainForm.DoHbButtonClick(Sender: TObject);
begin
  AsWish.MainForm.HBDeck.DoHbButtonClick(Self, Sender);
end;

procedure TAsWishMainForm.DoFormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  AsWish.MainForm.HBDeck.DoFormKeyDown(Self, Sender, Key, Shift);
end;

procedure TAsWishMainForm.TriggerHbCandidate(AIndex: Integer);
begin
  AsWish.MainForm.HBDeck.TriggerHbCandidate(Self, AIndex);
end;

procedure TAsWishMainForm.TriggerHbRegenerate;
begin
  AsWish.MainForm.HBDeck.TriggerHbRegenerate(Self);
end;

procedure TAsWishMainForm.TriggerHbOverride;
begin
  AsWish.MainForm.HBDeck.TriggerHbOverride(Self);
end;

procedure TAsWishMainForm.TriggerHbBack;
begin
  AsWish.MainForm.HBDeck.TriggerHbBack(Self);
end;

procedure TAsWishMainForm.TriggerHbCommit;
begin
  AsWish.MainForm.HBDeck.TriggerHbCommit(Self);
end;

procedure TAsWishMainForm.TriggerHbReject;
begin
  AsWish.MainForm.HBDeck.TriggerHbReject(Self);
end;

procedure TAsWishMainForm.TriggerHbExtractLesson;
begin
  AsWish.MainForm.HBDeck.TriggerHbExtractLesson(Self);
end;

procedure TAsWishMainForm.SetHbExtractControlsVisible(const AVisible: Boolean);
begin
  AsWish.MainForm.HBDeck.SetHbExtractControlsVisible(Self, AVisible);
end;

function TAsWishMainForm.GetHBShareConsent: Boolean;
begin
  Result := AsWish.MainForm.HBDeck.GetHBShareConsent(Self);
end;

procedure TAsWishMainForm.TriggerExtractLesson;
begin
  AsWish.MainForm.HBDeck.TriggerExtractLesson(Self);
end;

procedure TAsWishMainForm.UpdateHbDeckStatus(const AMsg: string);
begin
  AsWish.MainForm.HBDeck.UpdateHbDeckStatus(Self, AMsg);
end;

procedure TAsWishMainForm.BuildInspectorPanelUI;
begin
  AsWish.MainForm.Inspector.BuildInspectorPanelUI(Self);
end;

procedure TAsWishMainForm.DoInspectorCloseClick(Sender: TObject);
begin
  AsWish.MainForm.Inspector.DoInspectorCloseClick(Self, Sender);
end;

procedure TAsWishMainForm.DoInspectorSubmitClick(Sender: TObject);
begin
  AsWish.MainForm.Inspector.DoInspectorSubmitClick(Self, Sender);
end;

procedure TAsWishMainForm.DoInspectorIntentKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  AsWish.MainForm.Inspector.DoInspectorIntentKeyDown(Self, Sender, Key, Shift);
end;

function TAsWishMainForm.SubmitInspectorIntent: string;
begin
  Result := AsWish.MainForm.Inspector.SubmitInspectorIntent(Self);
end;

function TAsWishMainForm.PerformInspectorSubmit(const ANodeId, AText: string): string;
begin
  Result := AsWish.MainForm.Inspector.PerformInspectorSubmit(Self, ANodeId, AText);
end;

procedure TAsWishMainForm.BuildGhostsUI;
begin
  AsWish.MainForm.Ghosts.BuildGhostsUI(Self);
end;

procedure TAsWishMainForm.UpdateGhosts(const AText: string;
  const ANodes: TArray<string>);
begin
  AsWish.MainForm.Ghosts.UpdateGhosts(Self, AText, ANodes);
end;

procedure TAsWishMainForm.ClearGhosts;
begin
  AsWish.MainForm.Ghosts.ClearGhosts(Self);
end;

procedure TAsWishMainForm.DoGhostChipCloseClick(Sender: TObject);
begin
  AsWish.MainForm.Ghosts.DoGhostChipCloseClick(Self, Sender);
end;

procedure TAsWishMainForm.ToggleFullscreenReview;
begin
  AsWish.MainForm.Ghosts.ToggleFullscreenReview(Self);
end;

procedure TAsWishMainForm.BrowserCapturePreviewCompleted(Sender: TCustomEdgeBrowser; AResult: HResult);
begin
  AsWish.MainForm.Capture.BrowserCapturePreviewCompleted(Self, Sender, AResult);
end;

function TAsWishMainForm.WaitForBrowserReady(const AExpectedSnippet: string;
  ATimeoutMs: Integer; out ADomText: string): Boolean;
begin
  Result := AsWish.MainForm.Capture.WaitForBrowserReady(Self, AExpectedSnippet, ATimeoutMs, ADomText);
end;

function TAsWishMainForm.WaitForWebViewReady(ATimeoutMs: Integer): Boolean;
begin
  Result := AsWish.MainForm.Capture.WaitForWebViewReady(Self, ATimeoutMs);
end;

function TAsWishMainForm.DomExcerptForLog(const ARaw: string): string;
begin
  Result := AsWish.MainForm.Capture.DomExcerptForLog(Self, ARaw);
end;

function TAsWishMainForm.FormatDomDiagnostic(const ARaw: string): string;
begin
  Result := AsWish.MainForm.Capture.FormatDomDiagnostic(Self, ARaw);
end;

procedure TAsWishMainForm.FailDomAssert(const AMessage, ADomText: string);
begin
  AsWish.MainForm.Capture.FailDomAssert(Self, AMessage, ADomText);
end;

procedure TAsWishMainForm.DrainCaptureWarnings(const ALog: TStringList);
begin
  AsWish.MainForm.Capture.DrainCaptureWarnings(Self, ALog);
end;

procedure TAsWishMainForm.LogProgress(const ADetail: string);
begin
  AsWish.MainForm.Capture.LogProgress(Self, ADetail);
end;

procedure TAsWishMainForm.LogStepProgress(const AStep, AState: string);
begin
  AsWish.MainForm.Capture.LogStepProgress(Self, AStep, AState);
end;

procedure TAsWishMainForm.AddCaptureWarning(const AMsg: string);
begin
  AsWish.MainForm.Capture.AddCaptureWarning(Self, AMsg);
end;

function TAsWishMainForm.CaptureBrowserToStream(ABrowser: TEdgeBrowser;
  AStream: TMemoryStream): Boolean;
begin
  Result := AsWish.MainForm.Capture.CaptureBrowserToStream(Self, ABrowser, AStream);
end;

function TAsWishMainForm.CaptureControlBitmap(AControl: TWinControl;
  ABmp: Vcl.Graphics.TBitmap): Boolean;
begin
  Result := AsWish.MainForm.Capture.CaptureControlBitmap(Self, AControl, ABmp);
end;

procedure TAsWishMainForm.SaveControlImage(AControl: TWinControl; const AFilePath: string);
begin
  AsWish.MainForm.Capture.SaveControlImage(Self, AControl, AFilePath);
end;

procedure TAsWishMainForm.SaveWindowScreenshot(const AFilePath: string);
begin
  AsWish.MainForm.Capture.SaveWindowScreenshot(Self, AFilePath);
end;

procedure TAsWishMainForm.RunGuiVerification(const AProjectPath: string);
begin
  AsWish.MainForm.Capture.RunGuiVerification(Self, AProjectPath);
end;

end.
