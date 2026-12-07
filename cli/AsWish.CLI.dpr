{ ============================================================================
  AsWish.CLI -- headless command-line entry (Phase 5 B-P0).

  Reuses the same src/ services as the desktop app (no DeepShell/GUI
  dependency), so the full scan -> validate -> render pipeline can be
  exercised and tested without the GUI.

  Usage:
    AsWish.CLI init              <dir>              create .AsWish structure
    AsWish.CLI scan              <dir>              scan + build 4 projections + render
    AsWish.CLI generate          <dir>              export prompts (LLM call lives in the GUI)
    AsWish.CLI validate          <dir>              validate trees/issues YAML, exit 1 on errors
    AsWish.CLI render            <dir>              re-render HTML from YAML on disk
    AsWish.CLI health            <dir> [--json]     output health metrics snapshot
    AsWish.CLI decisions apply  <dir>              promote pending decisions
    AsWish.CLI bundle apply     <dir> <id> <act>   accept or reject a bundle
    AsWish.CLI ingest            <dir> <candidate> validate and merge candidate nodes
    AsWish.CLI intent            <dir> <id> <tree> <intent> record candidate user intent
    AsWish.CLI changeset         <dir> <id> <tree> <intent> generate structured change set
  ============================================================================ }

program AsWish.CLI;

{$APPTYPE CONSOLE}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  AsWish.Services.Project in '..\src\services\AsWish.Services.Project.pas',
  AsWish.Services.SpecStore in '..\src\services\AsWish.Services.SpecStore.pas',
  AsWish.Services.Scan in '..\src\services\AsWish.Services.Scan.pas',
  AsWish.Services.LLM in '..\src\services\AsWish.Services.LLM.pas',
  AsWish.Services.Settings in '..\src\services\AsWish.Services.Settings.pas',
  AsWish.Services.TreeBuilder in '..\src\services\AsWish.Services.TreeBuilder.pas',
  AsWish.Services.Render in '..\src\services\AsWish.Services.Render.pas',
  AsWish.Controller.ScanRender in '..\src\controllers\AsWish.Controller.ScanRender.pas',
  AsWish.Services.Render.Pages in '..\src\services\AsWish.Services.Render.Pages.pas',
  AsWish.Services.Render.Evidence in '..\src\services\AsWish.Services.Render.Evidence.pas',
  AsWish.Services.Render.Trees in '..\src\services\AsWish.Services.Render.Trees.pas',
  AsWish.Services.RenderDiff in '..\src\services\AsWish.Services.RenderDiff.pas',
  AsWish.Services.Prompts in '..\src\services\AsWish.Services.Prompts.pas',
  AsWish.Services.Decisions in '..\src\services\AsWish.Services.Decisions.pas',
  AsWish.Services.CandidateIngest in '..\src\services\AsWish.Services.CandidateIngest.pas',
  AsWish.Services.Snapshot in '..\src\services\AsWish.Services.Snapshot.pas',
  AsWish.Models in '..\src\models\AsWish.Models.pas',
  AsWish.Hash in '..\src\core\AsWish.Hash.pas',
  AsWish.TextIO in '..\src\core\AsWish.TextIO.pas',
  AsWish.Yaml.Writer in '..\src\core\AsWish.Yaml.Writer.pas',
  AsWish.Yaml.Parser in '..\src\core\AsWish.Yaml.Parser.pas',
  AsWish.Validation in '..\src\core\AsWish.Validation.pas',
  AsWish.Delphi.DfmParser in '..\src\core\AsWish.Delphi.DfmParser.pas',
  AsWish.Delphi.PasParser in '..\src\core\AsWish.Delphi.PasParser.pas',
  AsWish.Services.EvidenceCollector in '..\src\services\AsWish.Services.EvidenceCollector.pas',
  AsWish.Services.Difference in '..\src\services\AsWish.Services.Difference.pas',
  AsWish.Services.VisualWorkflow in '..\src\services\AsWish.Services.VisualWorkflow.pas',
  AsWish.Version in '..\src\core\AsWish.Version.pas',
  AsWish.UI.Intf in '..\src\core\AsWish.UI.Intf.pas',
  AsWish.Shell.Headless in '..\src\core\AsWish.Shell.Headless.pas',
  AsWish.Controller.IntentChange in '..\src\controllers\AsWish.Controller.IntentChange.pas',
  AsWish.Controller in '..\src\controllers\AsWish.Controller.pas',
  AsWish.CommandLine in '..\src\core\AsWish.CommandLine.pas',
  System.JSON,
  AsWish.CLI.Commands in 'AsWish.CLI.Commands.pas';

begin
  RunCliMain;
end.
