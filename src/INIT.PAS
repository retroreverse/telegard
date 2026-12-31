{ Startup checks and session initialization. }
unit INIT;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

procedure checkfiles;
procedure ConfirmInstall;
procedure ShowInstallInstructions;
procedure InitPaths;
procedure ExtractDistribution(ArchiveName, SourceDir, TargetDir: String; ShowProgress: Boolean);
procedure ExtractDefaults;
procedure SetDefaultConfig;
procedure install;

implementation

uses Crt, Dos, Common, Unpack, InitP, DosFile;

{ Check files using TELEGARD.OVR and DEFAULTS.TWS. }
procedure checkfiles;
var
  Complete: Boolean;  { Complete flag for checkfiles }
begin
  Complete := True;
  if not exist('TELEGARD.OVR') then Complete := False;
  if not exist('DEFAULTS.TWS') then Complete := False;
  if not exist('NOTES.TWS') then Complete := False;
  if not exist('MENUS.TWS') then Complete := False;
  if not exist('LANGUAGE.TWS') then Complete := False;
  if not exist('TEXT.TWS') then Complete := False;
  if not exist('UTILITY.TWS') then Complete := False;
  if not Complete then
  begin
    {$I+}
    WriteLn('One of the installation files is missing.  Please check to ensure that');
    WriteLn('the following files are in the same directory as TELEGARD.EXE:');
    WriteLn;
    WriteLn('     TELEGARD.OVR     MENUS.TWS      TEXT.TWS      LANGUAGE.TWS');
    WriteLn('     DEFAULTS.TWS     NOTES.TWS      UTILITY.TWS');
    WriteLn;
    WriteLn('Telegard 3.0 installation error.'#7#7#7);
    Halt(1);
    {$I-}
  end;
end;

{ Update Key during ConfirmInstall. }
procedure ConfirmInstall;
var
  Key: Char;  { Key for ConfirmInstall }
begin
  {$I+}
  WriteLn('A pre-configured version of Telegard 3.0 has not been found on your system (the');
  WriteLn('CONFIG.TG file was not found) -- a new installation may be required.');
  WriteLn;
  Write('Press ENTER to continue with new installation, ESC to exit to DOS . . . ');
  repeat Key := ReadKey until (Key = #13) or (Key = #27);
  Write(#13);
  ClrEol;
  if Key = #27 then
  begin
    WriteLn('Telegard 3.0 installation aborted.');
    Halt(0);
  end;
  {$I-}
end;

{ Show install instructions. }
procedure ShowInstallInstructions;
begin
  {$I+}
  WriteLn('The installation process for Telegard is largely automated.  A few questions');
  WriteLn('will be asked in the initial setup, and the remainder of the options can be');
  WriteLn('configured from within the system.');
  WriteLn;
  WriteLn('If you encounter any problems during this setup, please consult the');
  WriteLn('appropriate section of the documentation.  If the problem still persists,');
  WriteLn('feel free to contact one of the authorized Telegard Support Sites.');
  WriteLn;
  Write('Press ENTER to continue . . . ');
  repeat until ReadKey = #13;
  Write(#13);
  {$I-}
end;

{ Initialize paths and update Config.DataPath. }
procedure InitPaths;
var
  Key: Char;  { Key for InitPaths }
  I: Byte;
begin
  Config.DataPath := StartDir + '\DATA\';
  Config.TextPath := StartDir + '\TEXT\';
  Config.LangPath := StartDir + '\LANGUAGE\';
  Config.MenuPath := StartDir + '\MENUS\';
  Config.LogsPath := StartDir + '\LOGS\';
  Config.MsgPath := StartDir + '\MSGS\';
  Config.Semaphore := StartDir + '\SEMAPHOR\';
  Config.FilePath := StartDir + '\FILES\';
  Config.AttachPath := StartDir + '\FILES\ATTACHES\';
  Config.SwapPath := StartDir + '\SWAP\';
  Config.QWKLocalDLPath := StartDir + '\MSGS\QWKLOCAL\';
  Config.QWKLocalULPath := StartDir + '\MSGS\QWKLOCAL\';
  Config.ArcPath := FSearch('PKZIP.EXE', GetEnv('PATH'));
  Config.ProtPath := FSearch('GSZ.EXE', GetEnv('PATH'));
  if Config.ProtPath = '' then Config.ProtPath := FSearch('DSZ.EXE', GetEnv('PATH'));
  if Config.ArcPath = '' then Config.ArcPath := 'C:\DOS\'
  else
  begin
    I := Length(Config.ArcPath);
    while (I > 0) and (Config.ArcPath[I] <> '\') do
    begin
      Delete(Config.ArcPath, I, 1);
      Dec(I);
    end;
  end;
  if Config.ProtPath = '' then Config.ProtPath := 'C:\DOS\'
  else
  begin
    I := Length(Config.ProtPath);
    while (I > 0) and (Config.ProtPath[I] <> '\') do
    begin
      Delete(Config.ProtPath, I, 1);
      Dec(I);
    end;
  end;
  {$I+}
  repeat
    ClrScr;
    WriteLn('The installation process will create all neccessary directories for your');
    WriteLn('daily BBS operation (if they do not already exist on your system).  The');
    WriteLn('default directory definitions should be changed for security purposes.');
    WriteLn;
    WriteLn('TELEGARD directory     ', StartDir);
    WriteLn;
    WriteLn('1. Data files          ', Config.DataPath);
    WriteLn('2. File area files     ', Config.FilePath);
    WriteLn('3. Messsage files      ', Config.MsgPath);
    WriteLn('4. Language files      ', Config.LangPath);
    WriteLn('5. Log storage         ', Config.LogsPath);
    WriteLn('6. Default text files  ', Config.TextPath);
    WriteLn('7. Default menu files  ', Config.MenuPath);
    WriteLn('8. Archiver utilities  ', Config.ArcPath);
    WriteLn('9. Protocol utilities  ', Config.ProtPath);
    WriteLn;
    Write('Enter option, ENTER to accept, ESC to abort installation: ');
    Key := ReadKey;
    if Key <> #13 then WriteLn;
    case Key of
      '1': askpath(1, 'Data files', Config.DataPath, 60, False);
      '2': askpath(13, 'FileArea data files', Config.FilePath, 60, False);
      '3': askpath(6, 'MessageArea data files', Config.MsgPath, 60, False);
      '4': askpath(3, 'Language data files', Config.LangPath, 60, False);
      '5': askpath(5, 'Logs', Config.LogsPath, 60, False);
      '6': askpath(2, 'Default text files', Config.TextPath, 60, False);
      '7': askpath(4, 'Default menu files', Config.MenuPath, 60, False);
      '8': askpath(10, 'Archive utilities', Config.ArcPath, 40, False);
      '9': askpath(11, 'Protocol utilities', Config.ProtPath, 40, False);
    end;
    if Key = #27 then Halt(0);
  until Key = #13;
  Write(#13);
  {$I-}
  Config.AttachPath := Config.FilePath + 'ATTACHES\';
  Config.QWKLocalDLPath := Config.MsgPath + 'QWKLOCAL\';
  Config.QWKLocalULPath := Config.MsgPath + 'QWKLOCAL\';
end;

{ Extract distribution and update ErrorCode. }
procedure ExtractDistribution(ArchiveName, SourceDir, TargetDir: String; ShowProgress: Boolean);
var
  ErrorCode: Byte;  { Error code from unpackarc }
begin
  ErrorCode := unpackarc(ArchiveName, SourceDir, TargetDir, ShowProgress, True);
  if (ErrorCode <> 0) and (ErrorCode <> 4) then Halt(5);
end;

{ Extract defaults using ClrEol. }
procedure ExtractDefaults;
begin
  ClrScr;
  {$I+}
  WriteLn('The installation process will now unpack the pre-configured data files into');
  WriteLn('the proper directories.  These files contain default menus, text files,');
  WriteLn('a few required utilities, a set of data files and a set of reference notes.');
  WriteLn('The reference notes will be placed into .\NOTES\ for future reading.');
  WriteLn;
  Write('Press ENTER to continue . . . ');
  repeat until ReadKey = #13;
  Write(#13);
  ClrEol;
  {$I-}
  ExtractDistribution('NOTES', '', StartDir + '\NOTES\', False);
  ExtractDistribution('UTILITY', '', StartDir, False);
  ExtractDistribution('DEFAULTS', '', Config.DataPath, False);
  ExtractDistribution('MENUS', '', Config.MenuPath, False);
  ExtractDistribution('TEXT', '', Config.TextPath, False);
  ExtractDistribution('LANGUAGE', '', Config.LangPath, False);
end;

{ Set default config and update Config.versionid. }
procedure SetDefaultConfig;
var
  Level: Integer;  { Index into timeallow }
begin
  InitPaths;
  Config.versionid := 769;
  Config.bbsname := 'New BBS';
  Config.bbsphone := '000-000-0000';
  Config.bbslocation := 'City, State/Province';
  Config.sysopname := 'New SysOp';
  Config.bulletprefix := 'BULLET';
  Config.sysoppw := 'SYSOP';
  Config.nodecheck := 10;
  Config.timeoutbell := 4;
  Config.timeout := 5;
  Config.backsysoplogs := 7;
  Config.wfcblanktime := 2;
  Config.chatpagelen := 15;
  Config.printerport := 1;
  Config.chatattempts := 3;
  Config.sysopcolor := 9;
  Config.usercolor := 14;
  Config.chatreason := True;
  Config.chattime := True;
  Config.swaponarchive := True;
  Config.swapondoor := True;
  Config.swapondosshell := True;
  Config.swaponevent := True;
  Config.swaponfse := True;
  Config.swaponsysbat := True;
  Config.swaponxfer := True;
  Config.swapshell := True;
  Config.envspace := 400;
  Config.openfiletimeout := 30;
  Config.openfileabort := 90;
  for Level := 0 to 255 do
  begin
    Config.timeallow[Level] := 45;
    Config.callallow[Level] := 5;
    Config.dlratio[Level] := 5;
    Config.dlkratio[Level] := 10;
    Config.postratio[Level] := 5;
    Config.dailykratio[Level] := 2048;
    Config.dailyratio[Level] := 20;
    Config.timebankmax[Level] := 120;
    Config.timedeposit[Level] := 30;
    Config.timewithdraw[Level] := 30;
  end;
  Config.lastcallers := 3;
  Config.ansitype := 1;
  Config.maxlogontries := 3;
  Config.maxlogonmins := 10;
  Config.datapw := True;
  Config.voicepw := True;
  Config.lcallinlogon := 1;
  Config.offhooklocallogon := True;
  Config.iemsi := True;
  Config.checkmulti := True;
  Config.logonmenu := 'MAIN';
  Config.watcharea := 'EMAIL';
  Config.inquiryarea := 'EMAIL';
  Config.passdays := 45;
  Config.newuserlevel := 'A';
  Config.updatelocal := True;
  Config.timeleftbank := True;
  Config.minbaud := 300;
  Config.graphicsbaud := 2400;
  Config.newiemsi := True;
  Config.linelen := 80;
  Config.pagelen := 24;
  Config.opensystem := True;
  Config.newiemsi := True;
  Config.batchfileext := 'BAT';
  Config.minspaceforpost := 100;
  Config.ccmail := 's200';
  Config.creq := 's200';
  Config.fileattach := 's100';
  Config.normpubpost := 's0';
  Config.normprivpost := 's0';
  Config.normnetpost := 's0';
  Config.nopostratio := 's250';
  Config.anonpubread := 's200';
  Config.anonprivread := 's200';
  Config.anonpubpost := 's200';
  Config.anonprivpost := 's200';
  Config.crosspost := 's200';
  Config.fileattachnet := 's100';
  Config.smartquote := True;
  Config.checkfsesave := True;
  Config.netconfirm := True;
  Config.msguploads := True;
  Config.sop := 's255xL';
  Config.csop := 's250';
  Config.spw := 's200';
  Config.qwkwelcomefile := 'WELCOME';
  Config.qwknewsfile := 'NEWS';
  Config.qwkgoodbyefile := 'LOGOFF';
  Config.qwkarc := 'ZIP';
  Config.blindulacs := '%';
  Config.wfc[1] := 112;
  Config.wfc[2] := 127;
  Config.wfc[3] := 116;
  Config.wfc[4] := 25;
  Config.wfc[5] := 25;
  Config.wfc[6] := 23;
  Config.wfc[7] := 30;
  Config.wfc[8] := 27;
  Config.wfc[9] := 18;
  Config.wfc[10] := 113;
  Config.searchdup := True;
  Config.globaldl := True;
  Config.allowdldesc := True;
  Config.importfileid := True;
  Config.nodupeext := True;
  Config.maxintemp := 500;
  Config.minspaceul := 500;
  Config.unlistfp := 5;
  Config.dlchecktype := 1;
  Config.ulfpkbyte := 10;
  Config.ulfpforfile := 1;
  Config.ulfpforuser := 1;
  Config.sysopulbase := 'SYSOP';
  Config.seeunval := 's200';
  Config.dlunval := 's250';
  Config.ulvalreq := '%';
  Config.dlunavail := '%';
  Config.virusscanner := 'C:\THDPRO\THDPRO.EXE ~AF ~CP';
  Config.testpath := 'C:\THDPRO\';
  Config.useTESTINFO := True;
  Config.ulbase := 'UPLOADS';
  Config.filepwacs := 's250';
end;

{ Update HangUp and next during install. }
procedure install;
begin
  HangUp := False;
  next := False;
  ConfirmInstall;
  ClrScr;
  lcolor(14);
  {$I+}
  WriteLn;
  WriteLn(centre(verline(1), 75));
  WriteLn(centre(verline(2), 75));
  WriteLn;
  lcolor(7);
  Window(1, 6, 80, 25);
  checkfiles;
  ShowInstallInstructions;
  SetDefaultConfig;
  allocbuffers;
  findbadpaths;
  if not mkpath(StartDir + '\NOTES') then;
  ExtractDefaults;
  ClrScr;
  WriteLn('The installation process will create all neccessary data files for your');
  WriteLn('daily BBS operation.  These files will be automatically re-created if');
  WriteLn('they are ever damaged (just delete the damaged file).');
  WriteLn;
  Write('Press ENTER to continue . . . ');
  repeat until ReadKey = #13;
  Write(#13);
  ClrEol;
  initp1;
  Rewrite(ConfigFile);
  Write(ConfigFile, Config);
  Close(ConfigFile);
  ClrScr;
  WriteLn('Congratulations!  Your Telegard 3.0 BBS is almost completely pre-configured.');
  WriteLn;
  WriteLn('To complete your installation, refer back to the INSTALL.DOC documentation');
  WriteLn('and finish all of the neccessary steps.');
  WriteLn;
  WriteLn('Enjoy and thanks for trying Telegard 3.0!');
  Halt(0);
  {$I-}
end;

end.
