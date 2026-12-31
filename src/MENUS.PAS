{ Menu paths, selection and session setup. }
unit Menus;

{$A+,B+,F+,G-,I-,O-,R-,S-,V-}

interface

uses Common;

function MenuFilePath(FileName: String): String;
procedure ApplyDefaultMenuMode;
procedure SelectMenu(var Handled: Boolean; var Keys: astr; Kind: Char; Argument: astr);
procedure LoadMenu(IncludeGlobal: Boolean);
procedure StartMenuSession;
procedure ReadMenuInput(var Command: String);
procedure ReadMenuCommand(var Command: String);
procedure PromptMenuCommand(var Command: String);
procedure FindMenuCommand(Command: String; var Index: Integer; Count: Integer; var Exists, Visible: Boolean);
procedure ExecuteMenuCommand(Command: String; var ResultText: String);
function MenuArgument(Index: Integer; Arguments: String): String;
procedure domenucommand(var Handled: Boolean; Command: String; var ResultText: astr);

implementation

uses
  SHORTMSG, Menus2, Common3, SysOp11, SysOp21, Script, Logon2, Doors,
  FileEdit, FileQue, File1, DosFile, Misc1, MailRead, NodeList, Email,
  MiscX, Groups, Language, CUser, SysOp10, QWK, AutoMsg, ArcEdit,
  SysOp6, SysOp9, GroupEd, LangEdit, SysOp8, NodeEdit, SysOp7, SysOp1,
  SysOp3, SysOp2, FileTest;

var
  HasAutoExec: Boolean;  { Has auto exec flag }

{ Build the file path for the selected menu. }
function MenuFilePath(FileName: String): String;
var
  Path: String;  { Path for MenuFilePath }
begin
  if CurLanguage.menuspath <> '' then
  begin
    Path := CurLanguage.menuspath + FileName;
    if not exist(Path) then
      if CurLanguage.checkmenus then
      begin
        Path := Config.MenuPath + FileName;
        if not exist(Path) then Path := CurLanguage.menuspath + FileName;
      end;
  end
  else Path := Config.MenuPath + FileName;
  MenuFilePath := allcaps(Path);
end;

{ Select menu and update MenuName. }
procedure SelectMenu(var Handled: Boolean; var Keys: astr; Kind: Char; Argument: astr);
var
  Options, MenuName: astr;  { Options and menu name for SelectMenu }
  Separator: Integer;  { Separator for SelectMenu }
begin
  if (Kind = '^') or (Kind = '/') then
  begin
    MenuName := Argument;
    Separator := Pos(';', Argument);
    if Separator <> 0 then MenuName := Copy(MenuName, 1, Separator - 1);
    if (Argument <> '') and ((Kind = '^') or (MenuDepth <> 8)) then
    begin
      Options := Argument;
      if Separator <> 0 then Options := Copy(Options, Separator + 1, Length(Options));
      if Copy(Options, 1, 1) = 'C' then MenuDepth := 0;
      Separator := Pos(';', Options);
      if (Separator = 0) or (Length(Options) = 1) then Options := ''
      else Options := Copy(Options, Separator + 1, Length(Options));
      if Kind = '/' then
      begin
        Inc(MenuDepth);
        MenuStack[MenuDepth] := stripname(MenuOverridePath);
      end;
    end;
    if MenuName <> '' then
    begin
      PreviousMenuPath := MenuOverridePath;
      MenuOverridePath := MenuFilePath(MenuName + '.MNU');
      Handled := True;
      if Options <> '' then Keys := allcaps(Options);
      MenuOverride := True;
    end;
  end
  else if Kind = '\' then
  begin
    Options := Argument;
    if MenuDepth <> 0 then
    begin
      PreviousMenuPath := MenuOverridePath;
      MenuOverridePath := MenuFilePath(MenuStack[MenuDepth]);
      Dec(MenuDepth);
    end;
    if Copy(Options, 1, 1) = 'C' then MenuDepth := 0;
    Handled := True;
    Separator := Pos(';', Options);
    if Separator <> 0 then
      Keys := allcaps(Copy(Options, Separator + 1, Length(Options)));
    MenuOverride := True;
  end;
end;

{ Start menu session and update Denied. }
procedure StartMenuSession;
var
  Password: String;  { Password for StartMenuSession }
  Denied: Boolean;  { Denied flag for StartMenuSession }
begin
  LoadMenu(True);
  Denied := False;
  if not aacs(menur.MenuACS) then Denied := True
  else if menur.Password <> '' then
  begin
    Password := '';
    inputmain('~SM`0CPassword: `0B', Password, [' '..#254],
      Ord(LangChar(343, 1)), 15, 1, 0);
    Denied := Password <> menur.Password;
  end;
  if Denied then
  begin
    pausemsg(LangStr(380));
    lprintn(381);
    MenuOverridePath := MenuFilePath(menur.Fallback + '.MNU');
    LoadMenu(True);
  end
  else if Novice in ThisUser.Flags then chelplevel := 2
  else chelplevel := 1;
end;

{ Apply default menu mode and update chelplevel. }
procedure ApplyDefaultMenuMode;
begin
  if menur.helplevel <> 0 then chelplevel := menur.helplevel;
end;

{ Read menu input and update Command. }
procedure ReadMenuInput(var Command: String);
label
  InputDone;
var
  Queued, Current, Previous, SingleKeys, SlashKeys: astr;  { Queued, current, previous, single keys and slash keys for ReadMenuInput }
  Index: Integer;
  UnusedChars: array[1..2] of Char; { original stack slots }
  Key: Char;  { Key for ReadMenuInput }
  UnusedKey: Char;  { Reserved storage }
  SavedColor: Byte;  { Saved color for ReadMenuInput }
  UnusedFlag, UnusedFlag2: Boolean;  { Reserved storage }
  Done, HasSingle, HasSlash, HasLong, HasEnter, HasSpace, HasEsc, HasTab: Boolean;  { Done through has tab flag for ReadMenuInput }
begin
  Command := '';
  if buf <> '' then
    if Copy(buf, 1, 1) = '`' then
    begin
      buf := Copy(buf, 2, Length(buf) - 1);
      Index := Pos('`', buf);
      if Index <> 0 then
      begin
        Command := allcaps(Copy(buf, 1, Index - 1));
        buf := Copy(buf, Index + 1, Length(buf) - Index);
        nl;
        Exit;
      end;
    end;

  SingleKeys := '?';
  SlashKeys := '';
  HasSingle := False;
  HasSlash := False;
  HasLong := False;
  HasEnter := False;
  HasSpace := False;
  HasEsc := False;
  { The original leaves HasTab unset until it finds a TAB binding. }
  for Index := 1 to noc do
    if aacs(cmdr^[Index].ACS) then
      if cmdr^[Index].Keys = 'ENTER' then HasEnter := True
      else if cmdr^[Index].Keys = 'SPACE' then HasSpace := True
      else if cmdr^[Index].Keys = 'ESC' then HasEsc := True
      else if cmdr^[Index].Keys = 'TAB' then HasTab := True
      else if Length(cmdr^[Index].Keys) = 1 then
      begin
        HasSingle := True;
        SingleKeys := SingleKeys + cmdr^[Index].Keys;
      end
      else if (cmdr^[Index].Keys[1] = '/') and (Length(cmdr^[Index].Keys) = 2) then
      begin
        HasSlash := True;
        SlashKeys := SlashKeys + cmdr^[Index].Keys[2];
      end
      else HasLong := True;

  SavedColor := curco;
  Done := False;
  Current := '';
  if (not (ForceKey in menur.MenuFlags)) and
     ((FLInput in ThisUser.Flags) or (ForceFullLine in menur.MenuFlags)) then
  begin
    Command := '';
    input('', Command, 60, 1, 4);
  end
  else
  begin
    repeat
      getkey(Key);
      Key := UpCase(Key);
      Previous := Current;
      if Current = '' then
      begin
        if Key = #9 then
        begin
          if HasTab then Current := 'TAB';
          Done := True;
          goto InputDone;
        end
        else if Key = #27 then
        begin
          if HasEsc then Current := 'ESC';
          Done := True;
          goto InputDone;
        end
        else if Key = #13 then
        begin
          if HasEnter then Current := 'ENTER';
          Done := True;
          goto InputDone;
        end
        else if HasSpace and (Key = ' ') then
        begin
          Current := 'SPACE';
          Done := True;
          goto InputDone;
        end
        else if (Key = '/') and ((HasSlash or HasLong) or aacs(Config.Sop)) then Current := '/'
        else if (HasFileAreaCommand or HasMessageAreaCommand) and isdigit(Key) then Current := Key
        else if Pos(Key, SingleKeys) <> 0 then
        begin
          Done := True;
          Current := Key;
        end;
      end
      else if Current = '/' then
      begin
        if Key = #8 then Current := '';
        if (Key = '/') and (aacs(Config.Sop) or HasLong) then Current := Current + '/';
        if HasSlash and (Pos(Key, SlashKeys) <> 0) then
        begin
          Done := True;
          Current := Current + Key;
        end;
      end
      else if Copy(Current, 1, 2) = '//' then
      begin
        if Key = #13 then Done := True
        else if Key = #8 then Current := Copy(Current, 1, Length(Current) - 1)
        else if Key = #24 then
        begin
          for Index := 1 to Length(Current) - 2 do sprompt(#8' '#8);
          Current := '//';
          Previous := Current;
        end
        else if (Length(Current) < 62) and (Key >= ' ') and (Key <= #127) then
          Current := Current + Key;
      end
      else if (HasFileAreaCommand or HasMessageAreaCommand) and
              ((Length(Current) >= 1) and isdigit(Current[1])) then
      begin
        if Key = #8 then Current := Copy(Current, 1, Length(Current) - 1);
        if Key = #13 then Done := True;
        if isdigit(Key) then
        begin
          Current := Current + Key;
          if Length(Current) = 5 then Done := True;
        end;
      end;
      if (Length(Current) = 1) and (Length(Previous) = 2) then setc(SavedColor);
      if Previous <> Current then
      begin
        if Length(Current) > Length(Previous) then sprompt(Copy(Current, Length(Current), 1));
        if Length(Current) < Length(Previous) then sprompt(#8' '#8);
      end;
    until Done or HangUp;
InputDone:
    if Copy(Current, 1, 2) = '//' then Current := Copy(Current, 3, Length(Current) - 2);
    Command := Current;
    nl;
  end;

  if Pos(';', Command) <> 0 then
    if Copy(Command, 1, 2) <> '\\' then
    begin
      if not (FLInput in ThisUser.Flags) then
      begin
        Queued := Copy(Command, 2, Length(Command) - 1);
        if Copy(Queued, 1, 1) = '/' then Command := Copy(Queued, 1, 2)
        else Command := Copy(Queued, 1, 1);
        Queued := Copy(Queued, Length(Command) + 1, Length(Queued) - Length(Command));
      end
      else
      begin
        Queued := Copy(Command, Pos(';', Command) + 1, Length(Command) - Pos(';', Command));
        Command := Copy(Command, 1, Pos(';', Command) - 1);
      end;
      while Pos(';', Queued) <> 0 do Queued[Pos(';', Queued)] := #13;
      buf := buf + Queued;
    end;
end;

{ Read menu command and update LastMenuInput. }
procedure ReadMenuCommand(var Command: String);
begin
  ReadMenuInput(Command);
  LastMenuInput := Command;
end;

{ Prompt for menu command and update macok. }
procedure PromptMenuCommand(var Command: String);
var
  Index, Area: Integer;  { Index and area for PromptMenuCommand }
  UnusedFlag, Handled: Boolean;  { Reserved storage }
  UnusedLocal: Integer; { original stack slot }
begin
  tleft;
  macok := True;
  abort := False;
  if AboutScreenShown and ((ForcePause in menur.MenuFlags) and (chelplevel > 1)) then pausescr;
  AboutScreenShown := False;
  Command := '';
  Handled := False;
  if HasAutoExec then
  begin
    for Index := 1 to noc do
      if cmdr^[Index].Keys = 'AUTOEXEC' then
        if aacs(cmdr^[Index].ACS) then
          domenucommand(Handled, cmdr^[Index].CmdType + cmdr^[Index].Options, Command);
    AboutScreenShown := False;
  end;
  ApplyDefaultMenuMode;
  showthismenu;
  menuprompt;
  if Command = '' then ReadMenuCommand(Command);
  if Command = '?' then
  begin
    Command := '';
    Inc(chelplevel);
    if chelplevel > 3 then chelplevel := 3;
    if (chelplevel >= 3) and (menur.HelpFile = '*OFF*') then chelplevel := 2;
  end
  else if Novice in ThisUser.Flags then chelplevel := 2
  else chelplevel := 1;
  if HasFileAreaCommand or HasMessageAreaCommand then
  begin
    Area := value(Command);
    if (Area <> 0) or (Copy(Command, 1, 1) = '0') then
    begin
      if HasFileAreaCommand then
      begin
        if (Area >= 0) and (Area <= maxulb) then changefileboard(cfbase(False, Area));
      end
      else if HasMessageAreaCommand then
        if (Area >= 0) and (Area <= numboards) then changeboard(cmbase(False, Area));
      Command := '';
    end;
  end;
end;

{ Find menu command and update Allowed. }
procedure FindMenuCommand(Command: String; var Index: Integer; Count: Integer; var Exists, Visible: Boolean);
var
  Allowed: Boolean;  { Allowed flag for FindMenuCommand }
begin
  Allowed := False;
  repeat
    Inc(Index);
    if Command = cmdr^[Index].Keys then
    begin
      Exists := True;
      if oksecurity(Index, Visible) then Allowed := True;
    end;
  until (Index > Count) or Allowed;
  if Index > Count then Index := 0;
end;

{ Execute menu command using FindMenuCommand. }
procedure ExecuteMenuCommand(Command: String; var ResultText: String);
var
  Allowed, Visible, Exists, Handled: Boolean;  { Allowed, visible, exists and handled flag for ExecuteMenuCommand }
  Count, Index: Integer;  { Count and index for ExecuteMenuCommand }
begin
  if ResultText <> '' then
  begin
    Command := ResultText;
    ResultText := '';
  end;
  if Command <> '' then
  begin
    Allowed := False;
    Exists := False;
    Visible := False;
    Handled := False;
    Count := noc;
    Index := 0;
    repeat
      FindMenuCommand(Command, Index, Count, Exists, Visible);
      if Index <> 0 then
      begin
        Allowed := True;
        domenucommand(Handled, cmdr^[Index].CmdType + cmdr^[Index].Options, ResultText);
      end;
    until (Index = 0) or Handled;
    if not Handled then
      if (not Allowed) and (Command <> '') then
        if Visible and Exists then lprintn($183)
        else lprintn(388);
  end;
end;

{ Return Arguments. }
function MenuArgument(Index: Integer; Arguments: String): String;
var
  Current, SplitAt: Integer;  { Current and split at for MenuArgument }
begin
  Current := 1;
  while (Current < Index) and (Arguments <> '') do
  begin
    SplitAt := Pos(';', Arguments);
    if SplitAt <> 0 then Arguments := Copy(Arguments, SplitAt + 1, Length(Arguments) - SplitAt)
    else Arguments := '';
    Inc(Current);
  end;
  while Pos(';', Arguments) <> 0 do
    Arguments := Copy(Arguments, 1, Pos(';', Arguments) - 1);
  MenuArgument := Arguments;
end;

{ Update MenuOverride and Major during domenucommand. }
procedure domenucommand(var Handled: Boolean; Command: String; var ResultText: astr);
var
  Answer: String;  { Answer from MenuArgument }
  Index: Integer;  { Index into Command }
  Major, Minor, Key, DefaultKey, AbortKey: Char;  { Major, minor, key, default key and abort key for domenucommand }
  Invalid: Boolean;  { Invalid flag for domenucommand }
begin
  MenuOverride := False;
  ResultText := '';
  Major := Command[1];
  Minor := Command[2];
  Command := Copy(Command, 3, 253);
  Invalid := False;
  MsgAreaChanged := False;
  case Major of
    '-':
      case Minor of
        'C': WriteConsoleText(' ' + Command);
        'E': runscript(Command, True);
        'F', 'G', 'H', 'I':
          begin
            if Minor >= 'H' then nextpause := 1;
            printf(Command);
            if (Minor = 'G') or (Minor = 'H') then pausescr;
          end;
        'L': lprint(Command);
        'M': sendmsguser(MenuArgument(1, Command), MenuArgument(2, Command));
        'S': syslog(Command);
        'V': versioninfo;
        ';':
          begin
            for Index := 1 to Length(Command) do
              if Command[Index] = ';' then Command[Index] := #13;
            buf := buf + Command;
          end;
        '$':
          if MenuArgument(1, Command) <> '' then
          begin
            Answer := '';
            inputmain(MenuArgument(2, Command), Answer, [' '..#254],
              Ord(LangChar(343, 1)), 20, 1, 0);
            if Answer <> allcaps(MenuArgument(1, Command)) then
            begin
              Handled := True;
              if MenuArgument(3, Command) <> '' then lprint(MenuArgument(3, Command));
            end;
          end;
        'O':
          if (MenuArgument(1, Command) <> '') and (MenuArgument(2, Command) <> '') and
             (MenuArgument(3, Command) <> '') then
          begin
            Answer := MenuArgument(2, Command);
            DefaultKey := UpCase(Answer[1]);
            Answer := MenuArgument(3, Command);
            AbortKey := UpCase(Answer[1]);
            lprompt(MenuArgument(1, Command));
            onek(Key, DefaultKey + AbortKey + #13);
            if Key = #13 then Key := DefaultKey;
            if Key = AbortKey then Handled := True;
          end;
        'Y':
          if MenuArgument(1, Command) <> '' then
            if not pynq(MenuArgument(1, Command), MenuArgument(2, Command) = 'Y') then
              Handled := True;
        '!': Handled := True;
        '^', '/', '\': SelectMenu(Handled, ResultText, Minor, Command);
        else Invalid := True;
      end;
    'D':
      case Minor of
        'C', 'D', 'G', 'P', '-': DoDoorFunc(Minor, Command);
        else Invalid := True;
      end;
    'F':
      case Minor of
        'A': fbasechange(Command);
        'C': clearbatch(False);
        'D': idl(Command);
        'E': removebatchfiles(False);
        'F': search;
        'G': queuefiles(True);
        'I': getfileinfo;
        'K': searchd;
        'L': listfiles;
        'N': nf(Command);
        'P': pointdate;
        'Q':
          begin
            showbatch(False);
            nl;
          end;
        'S': listbatchfiles(False);
        'T': batchinfo;
        'U': iul(Command);
        'V': lfii(True);
        'Y': newfbases;
        'Z': setdirs;
        '%':
          begin
            lprintn(385);
            loaddrives;
          end;
        '#': lprintn(384);
        else Invalid := True;
      end;
    'H':
      case Minor of
        'C':
          begin
            runscript('LOGOFF 2', False);
            HangUp := True;
            logoffnow := True;
          end;
        'H', 'X':
          begin
            printf('LOGOFF');
            PrintfOk := False;
            Index := 0;
            repeat
              Inc(Index);
              printf('LOGOFF' + cstrl(Index));
            until HangUp or (PrintfOk or (Index = 9));
            runscript('LOGOFF 0', False);
            HangUp := True;
            if Minor = 'H' then next := False
            else hxlogoff := True;
          end;
        'I':
          begin
            runscript('LOGOFF 1', False);
            HangUp := True;
          end;
        else Invalid := True;
      end;
    'L':
      case Minor of
        'M':
          if ThisUser.Mailbox <> '' then
            if ThisUser.Mailbox = 'CLOSED' then lprintn(370)
            else lprintn(371);
        'S': rsm(True);
        'V': newvotes;
        else Invalid := True;
      end;
    'M':
      case Minor of
        'A': mbasechange(Command);
        'B':
          if nlexists then nlsearch(Command)
          else lprintn(1196);
        'C':
          if mailwaiting then
          begin
            nl;
            if (rmsg in ThisUser.AC) and (not cso) then
            begin
              abort := False;
              pausescr;
              readmail;
            end
            else if pynq(LangStr(365), False) then readmail;
          end;
        'E': ssmail(Command);
        'L': datescan;
        'N': nscan(Command, 7);
        'P':
          if Command = '' then post(board)
          else post(value(Command));
        'R': scanmessages(board);
        'S': stitles(board);
        'T': postfile(value(MenuArgument(1, Command)),
               MenuArgument(2, Command), MenuArgument(3, Command), MenuArgument(4, Command),
               MenuArgument(5, Command), MenuArgument(6, Command));
        'W': nscan(Command, 4);
        'Y': newmbases;
        'Z': chbds(False);
        '!': mbasestats;
        '#': lprintn(383);
        else Invalid := True;
      end;
    'N':
      case Minor of
        'C': if checknodemsg(NodeNumber) then begin end;
        'M': SendNodeMsg(MenuArgument(1, Command), MenuArgument(2, Command));
        'S': update_nodestatus(NodeNumber, Command);
        'W': WhosOnline;
        else Invalid := True;
      end;
    'O':
      case Minor of
        'A': abbs(Command);
        'B': listbbs(Command);
        'C': reqchat(Command);
        'D': dailystats;
        'E': setflags(1, Command);
        'F': setflags(2, Command);
        'G': weeklystats(Command);
        'H': hourlystats(Command);
        'I': InitLanguage(Command, True);
        'L': cls;
        'M': mmacro;
        'N': editbbs(Command);
        'O': sysopstatus;
        'P':
          begin
            Answer := '0';
            if Pos(';', Command) > 0 then
            begin
              Answer := Copy(Command, Pos(';', Command) + 1, Length(Command));
              Delete(Command, Pos(';', Command), Length(Command));
            end;
            cstuff(value(Command), 2, Boolean(value(Answer)),
              ThisUser, CurrentUserNum);
            if Novice in ThisUser.Flags then chelplevel := 2
            else chelplevel := 1;
          end;
        'R': groupchange(Command);
        'S': Bulletins(Command);
        'U': ulist(Command);
        'V': vote;
        'W': todayscallers(Command);
        'X': lastcallers(Command);
        'Y': addvote;
        else Invalid := True;
      end;
    'Q':
      case Minor of
        'D': sendqwk;
        'O': qwkconfig(ThisUser, Command);
        'U': recieverep;
        'Z': chbds(True);
        else Invalid := True;
      end;
    'T':
      case Minor of
        'D': tbdeposit;
        'G': blackjack(Command);
        'W': tbwithdraw;
        'S': tbstatus;
        'T': tbtransfer;
        else Invalid := True;
      end;
    'U':
      case Minor of
        'A': replyamsg;
        'R': readamsg;
        'W': wamsg(Command);
        else Invalid := True;
      end;
    '*':
      begin
        if Minor in ['$'..'%', '0'..'6', '8'..'9'] then
        begin
          if not aacs(CurrentFileArea.SysOpACS) then Exit;
        end
        else if (Minor <> 'H') and (Minor <> 'O') and (Minor <> '7') then
          if not checkpw then Exit;
        case Minor of
          'A': begin syslog('* Archive manager'); poarcconfig; end;
          'E': begin syslog('* Events manager'); eventedit; end;
          'F': begin syslog('* File area manager'); dlboardedit; end;
          'G': begin syslog('* Group manager'); groupedit; end;
          'H': begin syslog('+ Viewed ZLOG'); zlog; end;
          'L': begin syslog('* Language manager'); languageedit; end;
          'M': begin syslog('* Message area manager'); boardedit; end;
          'N': begin syslog('* Node manager'); nodeeditor; end;
          '#':
            begin
              syslog('* Menu manager');
              PreviousMenuPath := MenuOverridePath;
              menu_edit;
              MenuReload := True;
              MenuOverridePath := PreviousMenuPath;
              StartMenuSession;
            end;
          'O': showlogs;
          'P': begin syslog('* Protocol manager'); exproedit; end;
          'U': begin syslog('* User manager'); uedit1; end;
          'V': begin syslog('* Voting question manager'); initvotes; end;
          'W':
            begin
              nl;
              if pynq('`0CDo you want to re-output VOTES.TXT? [~&Y]: `0B', False) then
              begin
                syslog('+ Re-outputted VOTES.TXT');
                voteprint;
              end;
              if pynq('`0CDo you want to see VOTES.TXT? [~&Y]: `0B', False) then
              begin
                syslog('+ Viewed VOTES.TXT');
                printfile(Config.DataPath + 'VOTES.TXT');
              end;
            end;
          'R':
            begin
              if Command = '' then
              begin
                lprintn(1945);
                if Command = '' then inputmain(LangStr(1946), Command, ['0'..'9'], 0, 3, 1, 0);
              end;
              if (Command <> '') and (value(Command) <> 0) then
                ssmnode(value(Command), 0, 3, '');
            end;
          'S': begin syslog('* System Configuration'); configmenu; end;
          'T': begin syslog('* System Manager'); managermenu; end;
          'X': chuser;
          '1': begin syslog('* Edited files'); editfiles; end;
          '2': begin syslog('* Sorted files'); sort; end;
          '3': uploadall;
          '4': testfiles;
          '5': adddiz;
          '6': addgifspecs;
          '7': do_unlisted_download(Command);
          '8': recalcpoints;
          '9': validatefiles;
          '0': rezipstuff;
          '$': dirf(True);
          '%': dirf(False);
          else Invalid := True;
        end;
      end;
    else Invalid := True;
  end;

  AboutScreenShown := (not MsgAreaChanged) or Invalid;
  if Invalid then
  begin
    syslog('Invalid menu command type "' + Major + Minor + Command + '"');
    if cso then
      lprint(LangStr(389) + ' ("' + Major + Minor + Command + '").')
    else lprint(LangStr(389) + LangStr(390));
  end;
  if MenuOverride then
  begin
    StartMenuSession;
    AboutScreenShown := False;
    if menur.NodeStat <> '' then update_nodestatus(NodeNumber, menur.NodeStat);
    if ResultText = '' then
      for Index := 1 to noc do
        if cmdr^[Index].Keys = 'FIRSTCMD' then
          if aacs(cmdr^[Index].ACS) then
          begin
            ResultText := 'FIRSTCMD';
            Exit;
          end;
  end;
end;

{ Load menu using GLOBAL.MNU. }
procedure LoadMenu(IncludeGlobal: Boolean);
var
  MenuFile: File;  { File opened using MenuOverridePath }
  GlobalHeader: MenuRec;  { Data read from MenuFile }
  UnusedText: astr; { original stack slot }
  Keys: astr;  { Keys for LoadMenu }
  Index, FirstCount: Integer;  { Index and first count for LoadMenu }
begin
  FirstMenuCommands := '';
  noc := 0;
  Assign(MenuFile, MenuOverridePath);
  OpenFile(MenuFile, 64, 1);
  if IOResult <> 0 then
  begin
    syslog('"' + MenuOverridePath + '" is MISSING - using fallback.');
    lprintn(391);
    lprintn(381);
    MenuOverridePath := MenuFilePath(menur.Fallback + '.MNU');
    Assign(MenuFile, MenuOverridePath);
    OpenFile(MenuFile, 64, 1);
    if IOResult <> 0 then
    begin
      syslog('Fallback "' + MenuOverridePath + '" is MISSING - hung user up.');
      lprintn(392);
      HangUp := True;
    end;
  end;
  if not HangUp then
  begin
    BlockRead(MenuFile, menur, SizeOf(MenuRec));
    while (noc < 75) and (not Eof(MenuFile)) do
    begin
      Inc(noc);
      BlockRead(MenuFile, cmdr^[noc], SizeOf(CommandRec));
    end;
    Close(MenuFile);
    if IncludeGlobal and menur.Global then
    begin
      Assign(MenuFile, MenuFilePath('GLOBAL.MNU'));
      OpenFile(MenuFile, 64, 1);
      if IOResult = 0 then
      begin
        BlockRead(MenuFile, GlobalHeader, SizeOf(MenuRec));
        while (noc < 75) and (not Eof(MenuFile)) do
        begin
          Inc(noc);
          BlockRead(MenuFile, cmdr^[noc], SizeOf(CommandRec));
        end;
        Close(MenuFile);
      end;
    end;
    HasMessageAreaCommand := False;
    HasFileAreaCommand := False;
    Keys := '';
    FirstCount := 0;
    HasAutoExec := False;
    for Index := 1 to noc do
    begin
      if cmdr^[Index].Keys <> Keys then
      begin
        if cmdr^[Index].Keys = 'AUTOEXEC' then HasAutoExec := True
        else
        begin
          if aacs(cmdr^[Index].ACS) then
            if (cmdr^[Index].Keys <> 'FIRSTCMD') and (cmdr^[Index].Keys <> 'TITLE') then
            begin
              Inc(FirstCount);
              if FirstCount <> 1 then FirstMenuCommands := FirstMenuCommands + ',';
              FirstMenuCommands := FirstMenuCommands + cmdr^[Index].Keys;
            end;
          Keys := cmdr^[Index].Keys;
        end;
      end;
      if cmdr^[Index].CmdType = 'M#' then HasMessageAreaCommand := True;
      if cmdr^[Index].CmdType = 'F#' then HasFileAreaCommand := True;
    end;
  end
  else Close(MenuFile);
end;

end.
