; printer-agent/installer/SambaTicketImpressao.iss
;
; CHANGELOG
; 2026-12-07: Terceira impressora: CAIXA (pedido completo com valores e soma).
; - Nova lista "Impressora do CAIXA" com botão Testar, ao lado de cozinha e
;   copa. Cada uma pode ficar em "(não usar esta estação)"; pelo menos uma
;   precisa ser escolhida. A mesma impressora pode servir a mais de uma estação.
; - O instalador passa --cashier ao gravar o config.json (nome vazio limpa).
; - A janela do assistente ficou 60 pixels mais alta e os campos foram
;   reposicionados para caber as três listas.
; 2026-11-30: Criado. Instalador "SambaTicket Impressão.exe" (Inno Setup 6.3 ou
; superior, compilado no Windows ou via Wine/GitHub Actions).
; - Instala por usuário, sem administrador: programa e dados em
;   %LOCALAPPDATA%\SambaTicket (a mesma pasta do config.json e do agent.log).
; - Detecta o navegador: Google Chrome (registro App Paths e pastas padrão);
;   sem Chrome usa o Microsoft Edge; sem nenhum dos dois, avisa e encerra.
; - Página "Impressoras": lista as impressoras reais do Windows (comando
;   --list-printers do próprio SambaTicketPrint.exe) e deixa escolher a da
;   COZINHA e a da COPA. Cada uma tem o botão "Testar" (comando --test-print).
;   Pelo menos uma estação precisa ser escolhida. A mesma impressora pode
;   servir às duas.
; - Depois de copiar os arquivos: grava o config.json (--write-config) e
;   inicia o serviço.
; - Atalho "SambaTicket" (menu Iniciar e área de trabalho): navegador em modo
;   dedicado (--app), com --kiosk-printing (fallback do window.print()) e perfil
;   próprio em %LOCALAPPDATA%\SambaTicket\perfil.
; - Inicialização com o Windows (HKCU Run): o serviço (sempre) e, opcional, o
;   SambaTicket no navegador. A desinstalação remove as duas chaves.
; - Reinstalar/atualizar: o AppId é fixo; o serviço em execução é encerrado
;   antes de trocar os arquivos e a lista de impressoras é pedida de novo.
; - Desinstalar: encerra o serviço e apaga programa, config.json, agent.log,
;   perfil do navegador e atalhos. Feche o SambaTicket antes de desinstalar
;   (um perfil aberto não pode ser apagado).
; - Parâmetro opcional /ORIGIN=https://dominio para tenants com domínio
;   próprio: vira origem permitida no config.json e endereço do atalho.
; - Arquivo salvo em UTF-8 com BOM (necessário para os acentos no Inno Setup).
; - AppId: nunca mudar (é o que faz o instalador reconhecer uma instalação
;   anterior). AppVersion deve acompanhar <Version> do SambaTicketPrint.csproj.
;
; Compilar (a partir de printer-agent/):
;   1) dotnet publish SambaTicketPrint -c Release -o publish
;   2) ISCC.exe installer\SambaTicketImpressao.iss
;   Saída: printer-agent\dist\SambaTicket Impressão.exe

[Setup]
AppId={{AE3137FB-CF16-4E7E-8907-272989FA039F}
AppName=SambaTicket Impressão
AppVersion=1.0.0
AppPublisher=SambaTicket
DefaultDirName={localappdata}\SambaTicket
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
DisableWelcomePage=no
PrivilegesRequired=lowest
UsedUserAreasWarning=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=SambaTicket Impressão
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName=SambaTicket Impressão
UninstallDisplayIcon={app}\SambaTicketPrint.exe
CloseApplications=no

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Messages]
WelcomeLabel1=SambaTicket Impressão
WelcomeLabel2=Este assistente instala o serviço que imprime as comandas da cozinha, da copa e o pedido completo do caixa direto nas impressoras do Windows, com o corte automático do papel.%n%nVocê vai escolher as impressoras e testar cada uma. Clique em Avançar para continuar.

[Tasks]
Name: "desktopicon"; Description: "Criar um atalho do SambaTicket na área de trabalho"
Name: "autodash"; Description: "Abrir o SambaTicket automaticamente quando o Windows iniciar"

[Files]
Source: "..\publish\SambaTicketPrint.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\publish\SambaTicketPrint.exe"; DestDir: "{tmp}"; Flags: dontcopy

[Icons]
Name: "{autoprograms}\SambaTicket"; Filename: "{code:BrowserExe}"; Parameters: "{code:BrowserParams}"
Name: "{autodesktop}\SambaTicket"; Filename: "{code:BrowserExe}"; Parameters: "{code:BrowserParams}"; Tasks: desktopicon

[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "SambaTicketPrint"; ValueData: """{app}\SambaTicketPrint.exe"""; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "SambaTicketDashboard"; ValueData: """{code:BrowserExe}"" {code:BrowserParams}"; Tasks: autodash; Flags: uninsdeletevalue

[Run]
Filename: "{code:BrowserExe}"; Parameters: "{code:BrowserParams}"; Description: "Abrir o SambaTicket agora"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM SambaTicketPrint.exe"; Flags: runhidden; RunOnceId: "StopAgent"

[UninstallDelete]
Type: filesandordirs; Name: "{localappdata}\SambaTicket\perfil"
Type: files; Name: "{localappdata}\SambaTicket\config.json"
Type: files; Name: "{localappdata}\SambaTicket\config.json.tmp"
Type: files; Name: "{localappdata}\SambaTicket\agent.log"
Type: files; Name: "{localappdata}\SambaTicket\agent.log.1"

[Code]
const
  AgentName = 'SambaTicketPrint.exe';
  NoneItem = '(não usar esta estação)';
  DefaultOrigin = 'https://sambaticket.web.app';

var
  BrowserPath: String;
  AgentExtracted: Boolean;
  PrintersLoaded: Boolean;
  PrinterPage: TWizardPage;
  KitchenCombo: TNewComboBox;
  BarCombo: TNewComboBox;
  CashierCombo: TNewComboBox;
  PaperCombo: TNewComboBox;
  StatusLabel: TNewStaticText;

// ---------------------------------------------------------------------------
// Endereço e navegador
// ---------------------------------------------------------------------------

function OriginUrl: String;
begin
  Result := Trim(ExpandConstant('{param:ORIGIN|}'));
  if Result = '' then
    Result := DefaultOrigin;
  while (Length(Result) > 0) and (Result[Length(Result)] = '/') do
    Delete(Result, Length(Result), 1);
end;

function RegistryBrowser(const Root: Integer; const ExeName: String): String;
var
  Path: String;
begin
  Result := '';
  if RegQueryStringValue(Root, 'Software\Microsoft\Windows\CurrentVersion\App Paths\' + ExeName, '', Path) then
  begin
    Path := RemoveQuotes(Path);
    if FileExists(Path) then
      Result := Path;
  end;
end;

function FindBrowser: String;
var
  Path: String;
begin
  // Google Chrome (preferido)
  Result := RegistryBrowser(HKCU, 'chrome.exe');
  if Result <> '' then Exit;
  Result := RegistryBrowser(HKLM, 'chrome.exe');
  if Result <> '' then Exit;
  Path := ExpandConstant('{commonpf64}\Google\Chrome\Application\chrome.exe');
  if FileExists(Path) then begin Result := Path; Exit; end;
  Path := ExpandConstant('{commonpf32}\Google\Chrome\Application\chrome.exe');
  if FileExists(Path) then begin Result := Path; Exit; end;
  Path := ExpandConstant('{localappdata}\Google\Chrome\Application\chrome.exe');
  if FileExists(Path) then begin Result := Path; Exit; end;

  // Microsoft Edge (alternativa, também baseado no Chromium)
  Result := RegistryBrowser(HKLM, 'msedge.exe');
  if Result <> '' then Exit;
  Path := ExpandConstant('{commonpf32}\Microsoft\Edge\Application\msedge.exe');
  if FileExists(Path) then begin Result := Path; Exit; end;
  Path := ExpandConstant('{commonpf64}\Microsoft\Edge\Application\msedge.exe');
  if FileExists(Path) then begin Result := Path; Exit; end;

  Result := '';
end;

function BrowserName: String;
begin
  if Pos('msedge', Lowercase(BrowserPath)) > 0 then
    Result := 'Microsoft Edge'
  else
    Result := 'Google Chrome';
end;

// Usadas em [Icons], [Registry] e [Run] por {code:...}.
function BrowserExe(Param: String): String;
begin
  Result := BrowserPath;
end;

function BrowserParams(Param: String): String;
begin
  Result := '--app=' + OriginUrl + '/dashboard --kiosk-printing --no-first-run --no-default-browser-check --user-data-dir="'
    + ExpandConstant('{localappdata}\SambaTicket\perfil') + '"';
end;

// ---------------------------------------------------------------------------
// Serviço (SambaTicketPrint.exe) usado durante o assistente
// ---------------------------------------------------------------------------

function AgentTemp: String;
begin
  if not AgentExtracted then
  begin
    ExtractTemporaryFile(AgentName);
    AgentExtracted := True;
  end;
  Result := ExpandConstant('{tmp}\' + AgentName);
end;

function ReadFirstLine(const FileName: String): String;
var
  Lines: TArrayOfString;
begin
  Result := '';
  if LoadStringsFromFile(FileName, Lines) then
    if GetArrayLength(Lines) > 0 then
      Result := Trim(Lines[0]);
end;

function SelectedName(Combo: TNewComboBox): String;
begin
  Result := '';
  if Combo.ItemIndex > 0 then
    Result := Combo.Items[Combo.ItemIndex];
end;

function PaperValue: String;
begin
  if PaperCombo.ItemIndex = 1 then
    Result := '58'
  else
    Result := '80';
end;

function IndexOfItem(Combo: TNewComboBox; const Name: String): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Combo.Items.Count - 1 do
    if CompareText(Combo.Items[I], Name) = 0 then
    begin
      Result := I;
      Exit;
    end;
end;

procedure LoadPrinters;
var
  OutFile, KitchenBefore, BarBefore, CashierBefore: String;
  Lines: TArrayOfString;
  I, Code: Integer;
begin
  KitchenBefore := SelectedName(KitchenCombo);
  BarBefore := SelectedName(BarCombo);
  CashierBefore := SelectedName(CashierCombo);

  OutFile := ExpandConstant('{tmp}\printers.txt');
  DeleteFile(OutFile);

  KitchenCombo.Items.Clear;
  BarCombo.Items.Clear;
  CashierCombo.Items.Clear;
  KitchenCombo.Items.Add(NoneItem);
  BarCombo.Items.Add(NoneItem);
  CashierCombo.Items.Add(NoneItem);

  if Exec(AgentTemp, '--list-printers --out "' + OutFile + '"', '', SW_HIDE, ewWaitUntilTerminated, Code)
     and (Code = 0) and LoadStringsFromFile(OutFile, Lines) then
  begin
    for I := 1 to GetArrayLength(Lines) - 1 do
      if Trim(Lines[I]) <> '' then
      begin
        KitchenCombo.Items.Add(Lines[I]);
        BarCombo.Items.Add(Lines[I]);
        CashierCombo.Items.Add(Lines[I]);
      end;
  end;

  KitchenCombo.ItemIndex := IndexOfItem(KitchenCombo, KitchenBefore);
  BarCombo.ItemIndex := IndexOfItem(BarCombo, BarBefore);
  CashierCombo.ItemIndex := IndexOfItem(CashierCombo, CashierBefore);
  PrintersLoaded := True;

  if KitchenCombo.Items.Count <= 1 then
    StatusLabel.Caption := 'Nenhuma impressora foi encontrada. Instale a impressora no Windows e clique em Atualizar lista.'
  else
    StatusLabel.Caption := IntToStr(KitchenCombo.Items.Count - 1) + ' impressora(s) encontrada(s). Navegador: ' + BrowserName + '.';
end;

procedure TestStation(Combo: TNewComboBox; const Station, StationName: String);
var
  Printer, OutFile, Msg: String;
  Code: Integer;
begin
  Printer := SelectedName(Combo);
  if Printer = '' then
  begin
    MsgBox('Escolha primeiro a impressora da ' + StationName + '.', mbInformation, MB_OK);
    Exit;
  end;

  OutFile := ExpandConstant('{tmp}\test-' + Station + '.txt');
  DeleteFile(OutFile);

  if Exec(AgentTemp, '--test-print --station ' + Station + ' --printer "' + Printer + '" --paper ' + PaperValue
          + ' --out "' + OutFile + '"', '', SW_HIDE, ewWaitUntilTerminated, Code) and (Code = 0) then
  begin
    MsgBox('A comanda de teste foi enviada para "' + Printer + '".' + #13#10#13#10
      + 'Confira se o papel saiu e se a guilhotina cortou ao final.', mbInformation, MB_OK);
  end
  else
  begin
    Msg := ReadFirstLine(OutFile);
    if Msg = '' then
      Msg := 'Não foi possível executar o teste.';
    MsgBox('Falha no teste da impressora "' + Printer + '":' + #13#10 + Msg, mbError, MB_OK);
  end;
end;

procedure KitchenTestClick(Sender: TObject);
begin
  TestStation(KitchenCombo, 'kitchen', 'cozinha');
end;

procedure BarTestClick(Sender: TObject);
begin
  TestStation(BarCombo, 'bar', 'copa');
end;

procedure CashierTestClick(Sender: TObject);
begin
  TestStation(CashierCombo, 'cashier', 'caixa');
end;

procedure RefreshClick(Sender: TObject);
begin
  LoadPrinters;
end;

procedure PrinterPageActivate(Sender: TWizardPage);
begin
  if not PrintersLoaded then
    LoadPrinters;
end;

// ---------------------------------------------------------------------------
// Assistente
// ---------------------------------------------------------------------------

function InitializeSetup: Boolean;
begin
  BrowserPath := FindBrowser;
  if BrowserPath = '' then
  begin
    MsgBox('Não encontrei o Google Chrome (nem o Microsoft Edge) neste computador.' + #13#10#13#10
      + 'Instale o Google Chrome e abra este instalador de novo.', mbError, MB_OK);
    Result := False;
  end
  else
    Result := True;
end;

procedure InitializeWizard;
var
  HintLabel: TNewStaticText;
  Lbl: TNewStaticText;
  Btn: TNewButton;
  Width: Integer;
begin
  PrinterPage := CreateCustomPage(wpWelcome, 'Impressoras',
    'Escolha a impressora da cozinha, da copa e do caixa e confira com o botão Testar.');
  PrinterPage.OnActivate := @PrinterPageActivate;
  Width := PrinterPage.SurfaceWidth;
  WizardForm.Height := WizardForm.Height + ScaleY(60);

  Lbl := TNewStaticText.Create(PrinterPage);
  Lbl.Parent := PrinterPage.Surface;
  Lbl.Caption := 'Impressora da COZINHA:';
  Lbl.Left := 0;
  Lbl.Top := ScaleY(0);

  KitchenCombo := TNewComboBox.Create(PrinterPage);
  KitchenCombo.Parent := PrinterPage.Surface;
  KitchenCombo.Style := csDropDownList;
  KitchenCombo.Left := 0;
  KitchenCombo.Top := ScaleY(18);
  KitchenCombo.Width := Width - ScaleX(90);

  Btn := TNewButton.Create(PrinterPage);
  Btn.Parent := PrinterPage.Surface;
  Btn.Caption := 'Testar';
  Btn.Left := Width - ScaleX(80);
  Btn.Top := ScaleY(17);
  Btn.Width := ScaleX(80);
  Btn.Height := ScaleY(23);
  Btn.OnClick := @KitchenTestClick;

  Lbl := TNewStaticText.Create(PrinterPage);
  Lbl.Parent := PrinterPage.Surface;
  Lbl.Caption := 'Impressora da COPA:';
  Lbl.Left := 0;
  Lbl.Top := ScaleY(56);

  BarCombo := TNewComboBox.Create(PrinterPage);
  BarCombo.Parent := PrinterPage.Surface;
  BarCombo.Style := csDropDownList;
  BarCombo.Left := 0;
  BarCombo.Top := ScaleY(74);
  BarCombo.Width := Width - ScaleX(90);

  Btn := TNewButton.Create(PrinterPage);
  Btn.Parent := PrinterPage.Surface;
  Btn.Caption := 'Testar';
  Btn.Left := Width - ScaleX(80);
  Btn.Top := ScaleY(73);
  Btn.Width := ScaleX(80);
  Btn.Height := ScaleY(23);
  Btn.OnClick := @BarTestClick;

  Lbl := TNewStaticText.Create(PrinterPage);
  Lbl.Parent := PrinterPage.Surface;
  Lbl.Caption := 'Impressora do CAIXA (pedido completo com valores):';
  Lbl.Left := 0;
  Lbl.Top := ScaleY(112);

  CashierCombo := TNewComboBox.Create(PrinterPage);
  CashierCombo.Parent := PrinterPage.Surface;
  CashierCombo.Style := csDropDownList;
  CashierCombo.Left := 0;
  CashierCombo.Top := ScaleY(130);
  CashierCombo.Width := Width - ScaleX(90);

  Btn := TNewButton.Create(PrinterPage);
  Btn.Parent := PrinterPage.Surface;
  Btn.Caption := 'Testar';
  Btn.Left := Width - ScaleX(80);
  Btn.Top := ScaleY(129);
  Btn.Width := ScaleX(80);
  Btn.Height := ScaleY(23);
  Btn.OnClick := @CashierTestClick;

  Lbl := TNewStaticText.Create(PrinterPage);
  Lbl.Parent := PrinterPage.Surface;
  Lbl.Caption := 'Largura do papel (usada só nos testes):';
  Lbl.Left := 0;
  Lbl.Top := ScaleY(168);

  PaperCombo := TNewComboBox.Create(PrinterPage);
  PaperCombo.Parent := PrinterPage.Surface;
  PaperCombo.Style := csDropDownList;
  PaperCombo.Left := 0;
  PaperCombo.Top := ScaleY(186);
  PaperCombo.Width := ScaleX(160);
  PaperCombo.Items.Add('80 mm');
  PaperCombo.Items.Add('58 mm');
  PaperCombo.ItemIndex := 0;

  Btn := TNewButton.Create(PrinterPage);
  Btn.Parent := PrinterPage.Surface;
  Btn.Caption := 'Atualizar lista';
  Btn.Left := ScaleX(180);
  Btn.Top := ScaleY(185);
  Btn.Width := ScaleX(110);
  Btn.Height := ScaleY(23);
  Btn.OnClick := @RefreshClick;

  StatusLabel := TNewStaticText.Create(PrinterPage);
  StatusLabel.Parent := PrinterPage.Surface;
  StatusLabel.AutoSize := False;
  StatusLabel.WordWrap := True;
  StatusLabel.Left := 0;
  StatusLabel.Top := ScaleY(224);
  StatusLabel.Width := Width;
  StatusLabel.Height := ScaleY(32);
  StatusLabel.Caption := '';

  HintLabel := TNewStaticText.Create(PrinterPage);
  HintLabel.Parent := PrinterPage.Surface;
  HintLabel.AutoSize := False;
  HintLabel.WordWrap := True;
  HintLabel.Left := 0;
  HintLabel.Top := ScaleY(260);
  HintLabel.Width := Width;
  HintLabel.Height := ScaleY(48);
  HintLabel.Caption := 'Se a guilhotina não cortar no teste, ative o corte automático nas preferências da impressora no Windows (Configurações > Impressoras).';
end;

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if CurPageID = PrinterPage.ID then
  begin
    if (SelectedName(KitchenCombo) = '') and (SelectedName(BarCombo) = '')
       and (SelectedName(CashierCombo) = '') then
    begin
      MsgBox('Escolha pelo menos uma impressora (cozinha, copa ou caixa).', mbInformation, MB_OK);
      Result := False;
    end;
  end;
end;

// ---------------------------------------------------------------------------
// Instalação
// ---------------------------------------------------------------------------

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  // Atualização/reinstalação: encerra o serviço em execução para trocar o arquivo.
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM ' + AgentName, '', SW_HIDE, ewWaitUntilTerminated, Code);
  Sleep(800);
  Result := '';
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  Params, OutFile, Msg: String;
  Code: Integer;
begin
  if CurStep = ssPostInstall then
  begin
    OutFile := ExpandConstant('{tmp}\config-result.txt');
    DeleteFile(OutFile);

    Params := '--write-config --kitchen "' + SelectedName(KitchenCombo) + '" --bar "' + SelectedName(BarCombo)
      + '" --cashier "' + SelectedName(CashierCombo)
      + '" --origin "' + OriginUrl + '" --out "' + OutFile + '"';

    if not Exec(ExpandConstant('{app}\' + AgentName), Params, '', SW_HIDE, ewWaitUntilTerminated, Code) or (Code <> 0) then
    begin
      Msg := ReadFirstLine(OutFile);
      if Msg = '' then
        Msg := 'Não foi possível gravar a configuração.';
      SuppressibleMsgBox('Atenção: ' + Msg + #13#10#13#10
        + 'Abra o instalador de novo e escolha as impressoras.', mbError, MB_OK, IDOK);
    end;

    Exec(ExpandConstant('{app}\' + AgentName), '', '', SW_HIDE, ewNoWait, Code);
  end;
end;

// ---------------------------------------------------------------------------
// Desinstalação
// ---------------------------------------------------------------------------

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
    RemoveDir(ExpandConstant('{localappdata}\SambaTicket'));
end;
