{ Menu file and command editing. }
unit SYSOP7;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

type
  CommandHelpEntry = packed record
    Code: array[1..2] of Char;  { +0x00 Code entries in CommandHelpEntry }
    Offset: Word;  { +0x02 Offset in CommandHelpEntry }
    Length: Integer;  { +0x04 Length in CommandHelpEntry }
    HasOptions: Boolean;  { +0x06 Has options flag in CommandHelpEntry }
  end;

const
  CommandDisplayNames: array[0..2] of String[15] =
    ('ACS Dependant', 'Visible Always', 'Hidden Always');
  MenuHelpVersion: Word = 1;
  EditingMenuHeader: Boolean = False;
  MenuDisplayNames: array[0..3] of String[20] =
    ('User Settings', 'Forced Expert Mode', 'Forced Normal', 'Forced Extended');

var
  MenuFile: File;  { Binary file handle }
  CommandHelp: String;  { Command help in SYSOP7 }
  HelpEntry: CommandHelpEntry;  { Help entry in SYSOP7 }
  EditingMenuPath: String;  { Editing menu path in SYSOP7 }

procedure menu_edit;

implementation

uses
  MENUS, Common, Common3, DosFile, FileCopy, MailWrit, Menus2, StrUtil,
  SysOp21;

{ Read menu file using OpenFile. }
function ReadMenuFile: Boolean;
begin
  noc := 0;
  Assign(MenuFile, MenuOverridePath);
  OpenFile(MenuFile, 64, 1);
  if IOResult <> 0 then
  begin
    sprint('`0C"' + MenuOverridePath + '" does not exist.');
    ReadMenuFile := False;
  end
  else
  begin
    {$I+}
    BlockRead(MenuFile, menur, SizeOf(menur));
    while (not Eof(MenuFile)) and (noc <= maxmenucmds) do
    begin
      Inc(noc);
      BlockRead(MenuFile, cmdr^[noc], SizeOf(CommandRec));
    end;
    Close(MenuFile);
    {$I-}
    ReadMenuFile := True;
  end;
end;

{ Write menu file using BlockWrite. }
procedure WriteMenuFile;
var
  I: Integer;
begin
  Assign(MenuFile, MenuOverridePath);
  Rewrite(MenuFile, 1);
  {$I+}
  BlockWrite(MenuFile, menur, SizeOf(menur));
  for I := 1 to noc do BlockWrite(MenuFile, cmdr^[I], SizeOf(CommandRec));
  Close(MenuFile);
  {$I-}
end;

{ List menu commands and update SavedPause. }
procedure ListMenuCommands;
var
  Row, Column: Integer;  { Row and column for ListMenuCommands }
  Rows, SavedPause: Byte;  { Rows and saved pause for ListMenuCommands }
  Line, Rule: astr;  { Line and rule for ListMenuCommands }

  { Call mln for ListMenuCommands. }
  function CommandColumn(N: Integer): astr;
  begin
    CommandColumn := '`07' + mn(N, 3) +
      mln(cmdr^[N].Keys, 3) +
      mln(cmdr^[N].CmdType, 3) +
      mln(cmdr^[N].Options, 16);
  end;

begin
  SavedPause := pausemode;
  pausemode := 3;
  abort := False;
  if noc <> 0 then
  begin
    Rows := (noc + 2) div 3;
    Row := 0;
    Line := '`09';
    Rule := '';
    while (Row < noc) and (Row < 3) do
    begin
      Line := Line + '#  KE MC Options          ';
      Rule := Rule + '-- -- -- ---------------- ';
      Inc(Row);
      if noc = 4 then Inc(Row);
    end;
    print(Line);
    print(Rule);
    Row := 0;
    repeat
      Inc(Row);
      Line := CommandColumn(Row);
      for Column := 1 to 2 do
        if Rows * Column + Row <= noc then
          Line := Line + ' ' + CommandColumn(Rows * Column + Row);
      print(Line + '`07');
    until (Rows <= Row) or abort or HangUp;
  end
  else sprint('`0C**No Commands on this menu**');
  pausemode := SavedPause;
end;

{$I+}
{ Read help line using BlockRead. }
procedure ReadHelpLine(var F: File; var Left: Integer; var S: String);
var
  C: Char;  { Data read from F }
begin
  S := '';
  while (not Eof(F)) and (Left > 0) and (S[Length(S)] <> #13) do
  begin
    BlockRead(F, C, 1);
    S := S + C;
    Dec(Left);
  end;
  if S[Length(S)] = #13 then Delete(S, Length(S), 1);
end;

{ Access MENUS.DAT. }
procedure LookupCommandHelp(Code: String);
var
  Lo, Hi, Middle: Integer;  { Lo, hi and middle for LookupCommandHelp }
  F: File;  { File opened using Config.DataPath }
begin
  Assign(F, Config.DataPath + 'MENUS.DAT');
  OpenFile(F, 64, 1);
  BlockRead(F, HelpEntry, SizeOf(HelpEntry));
  Lo := 1;
  Hi := HelpEntry.Offset - 1;
  while Hi >= Lo do
  begin
    Middle := Trunc(Hi + Lo) div 2;
    Seek(F, Middle * SizeOf(HelpEntry));
    BlockRead(F, HelpEntry, SizeOf(HelpEntry));
    if Code > HelpEntry.Code then Lo := Middle + 1
    else if Code < HelpEntry.Code then Hi := Middle - 1
    else Hi := -2;
  end;
  if Hi = -2 then
  begin
    Seek(F, HelpEntry.Offset);
    Middle := HelpEntry.Length;
    ReadHelpLine(F, Middle, CommandHelp);
  end
  else
  begin
    HelpEntry.Offset := 0;
    Move(Code[1], HelpEntry.Code, 2);
    HelpEntry.HasOptions := True;
    CommandHelp := '** UNKNOWN MENU TYPE **';
  end;
  Close(F);
end;

{ List command help using MENUS.DAT. }
procedure ListCommandHelp(Category: String);
var
  I, Left, First, Last, Printed: Integer;  { I, left, first, last and printed for ListCommandHelp }
  Description: String;  { Description for ListCommandHelp }
  F: File;  { File opened using Config.DataPath }
begin
  Printed := 0;
  Assign(F, Config.DataPath + 'MENUS.DAT');
  OpenFile(F, 64, 1);
  BlockRead(F, HelpEntry, SizeOf(HelpEntry));
  Last := HelpEntry.Offset - 1;
  First := 1;
  if First <> 0 then
    for I := First to Last do
    begin
      Seek(F, I * SizeOf(HelpEntry));
      BlockRead(F, HelpEntry, SizeOf(HelpEntry));
      Left := HelpEntry.Length;
      Seek(F, HelpEntry.Offset);
      if (Category = '?') or (Category = '??') then
      begin
        if HelpEntry.Code[2] = #1 then
        begin
          ReadHelpLine(F, Left, Description);
          if Printed = 0 then
          begin
            nl;
            sprint('`0EAvailable list categories:');
            nl;
          end;
          HelpEntry.Code[2] := '?';
          sprompt(mln('`0B' + HelpEntry.Code + '  `07' + Description, 39));
          Inc(Printed);
          if not Odd(Printed) then nl;
        end;
      end
      else if HelpEntry.Code[1] = Category[1] then
      begin
        ReadHelpLine(F, Left, Description);
        if HelpEntry.Code[2] = #1 then
        begin
          nl;
          sprint('`0EAvailable ' + Description + ':');
          nl;
        end
        else
        begin
          sprompt(mln('`0B' + HelpEntry.Code + '  `07' + Description, 39));
          Inc(Printed);
          if not Odd(Printed) then nl;
        end;
      end;
    end;
  if Odd(Printed) then nl;
  nl;
  if Printed = 0 then
  begin
    sprint('`07Help category not found -- use "?" for a list of available categories.');
    nl;
  end;
  Close(F);
end;

{ Show command options using MENUS.DAT. }
procedure ShowCommandOptions;
var
  F: File;  { File opened using Config.DataPath }
  Line: String;  { Line for ShowCommandOptions }
  Lines, Left: Integer;  { Lines and left for ShowCommandOptions }
begin
  if not ((not HelpEntry.HasOptions) or (HelpEntry.Offset = 0)) then
  begin
    Assign(F, Config.DataPath + 'MENUS.DAT');
    OpenFile(F, 64, 1);
    Lines := 0;
    Seek(F, HelpEntry.Offset);
    Left := HelpEntry.Length;
    ReadHelpLine(F, Left, Line);
    while (not Eof(F)) and (Left > 0) do
    begin
      ReadHelpLine(F, Left, Line);
      if Lines = 0 then sprint('`0E' + Line)
      else
      begin
        if Lines = 1 then nl;
        sprint('`07' + Line);
      end;
      Inc(Lines);
    end;
    nl;
    Close(F);
  end;
end;
{$I-}

{ Edit menu command using LookupCommandHelp. }
procedure EditMenuCommand(MenuName: astr);
var
  Row, Reserved1, Reserved2, Entry, Reserved3: Integer;  { Row, reserved1, reserved2, entry and reserved3 for EditMenuCommand }
  DisplayKey, Key: Char;  { Display key and key for EditMenuCommand }
  Command, ReservedText: astr;  { Command and reserved text for EditMenuCommand }
  ReservedFlag: Boolean;  { Reserved storage }
  NoOptions: Boolean;  { No options flag for EditMenuCommand }
begin
  Key := ' ';
  if inuq('`09Modify which menu entry (~&1-~&2): `0B', Entry, 1, noc) then
  begin
    while (Key <> 'Q') and (not HangUp) do
    begin
      repeat
        if (cmdr^[Entry].Keys <> 'TITLE') and ((cmdr^[Entry].CmdType[1] <> HelpEntry.Code[1]) or
            (cmdr^[Entry].CmdType[2] <> HelpEntry.Code[2])) then
          LookupCommandHelp(cmdr^[Entry].CmdType);
        NoOptions := (not HelpEntry.HasOptions) and (cmdr^[Entry].Keys <> 'TITLE');
        with cmdr^[Entry] do
        begin
          if Key <> '?' then
          begin
            sysophead('Menu ' + MenuName + '.MNU - Editing command #' + cstrl(Entry) +
              ' (of ' + cstrl(noc) + ')');
            with cmdr^[Entry] do
            begin
              printopt('1. Long Description'#13#10'   ', qstr(mci(LDesc)));
              printopt('2. Short Description'#13#10'   ', qstr(mci(SDesc)));
              printopt('3. Keys       ', Keys);
              printopt('4. Command    ', aonoff(Keys <> 'TITLE', CmdType + ' - ' + CommandHelp, '`0EN/A'));
              printopt('5. Options    ', aonoff(NoOptions, '`0EN/A', qstr(Options)));
              printopt('6. Access     ', qstr(ACS));
              printopt('7. Display    ', CommandDisplayNames[ViewType]);
            end;
          end;
          nl;
          lprompt('`09Edit menu (?=help) : `0B');
          onek(Key, 'Q12345678[]J?'#13);
          nl;
          case Key of
            '1': begin
                   sprint('`07Enter long description:');
                   editorheader(71);
                   input('', LDesc, 70, 0, 2);
                 end;
            '2': begin
                   sprint('`07Enter short description:');
                   editorheader(36);
                   input('', SDesc, 35, 0, 2);
                 end;
            '3': begin
                   input('`09Enter command letters: `1F', Keys, 14, 1, 0);
                   if Keys = 'TITLE' then NoOptions := False;
                 end;
            '4': if Keys <> 'TITLE' then
                   repeat
                     Command := '';
                     input('`09Enter command type (?=List): `1F', Command, 2, 1, 0);
                     if Pos('?', Command) > 0 then ListCommandHelp(Command)
                     else if Command <> '' then
                     begin
                       LookupCommandHelp(Command);
                       if HelpEntry.Offset = 0 then pausemsg('`0CInvalid menu command!')
                       else
                       begin
                         CmdType := Command;
                         LookupCommandHelp(Command);
                         if not HelpEntry.HasOptions then cmdr^[Entry].Options := '';
                       end;
                     end;
                   until Pos('?', Command) = 0;
            '5': if NoOptions then pausemsg('`0CNo options are required for this menu type.')
                 else
                 begin
                   if Keys = 'TITLE' then
                   begin
                     sprint('`07Options: <bracket>;<command>;<desc>;<columns>');
                     nl;
                   end
                   else ShowCommandOptions;
                   input('`09Enter options: `0E', Options, 50, 0, 2);
                 end;
            '6': inputdefault('`07Enter required ACS:~SM`09:`1F', ACS);
            '7': begin
                   nl;
                   for Row := 0 to 2 do keyprompt(25, 11, CommandDisplayNames[Row], '');
                   nl;
                   lprompt('`09Enter menu display type: `0B');
                   onek(DisplayKey, #13'HVA');
                   case DisplayKey of
                     'H': ViewType := 2;
                     'V': ViewType := 1;
                     'A': ViewType := 0;
                   end;
                 end;
            '[': if Entry > 1 then Dec(Entry) else Key := ' ';
            ']': if Entry < noc then Inc(Entry) else Key := ' ';
            'J': if not inuq('`09Jump to entry (~&1-~&2): `0B', Entry, 1, noc) then Key := ' ';
            '?': begin
                   keyprompt(18, 11, #13'Redisplay', '#Modify item');
                   keyprompt(18, 11, '[Back entry', ']Forward entry');
                   keyprompt(18, 11, 'Jump to entry', 'Quit and save');
                 end;
          end;
        end;
      until (Key in ['J', 'Q', '[', ']']) or HangUp;
    end;
  end;
end;

{ Update Previous and EditingMenuPath during menu_edit. }
procedure menu_edit;
var
  Reserved: array[1..8] of Byte;  { Reserved storage }
  Key: Char;  { Key for menu_edit }
  Previous, SelectedFile, Destination, MenuName: astr;  { Previous, selected file, destination and menu name for menu_edit }

  { Create menu file and update menur.Prompt. }
  procedure CreateMenuFile(FileName: astr);
  begin
    Assign(MenuFile, FileName);
    Rewrite(MenuFile, 1);
    if IOResult = 0 then
    begin
      FillChar(menur, SizeOf(menur), 0);
      menur.MenuTitle[1] := '`02--- `0ENew Telegard Menu `02---';
      menur.MenuTitle[2] := '`02~SA';
      menur.Prompt := '`07Command (?=Help): ';
      menur.Fallback := 'MAIN';
      menur.Columns := 4;
      menur.Colours[1] := 7;
      menur.Colours[2] := 14;
      menur.Colours[3] := 7;
      menur.MenuFlags := [AutoTime];
      FillChar(cmdr^[1], SizeOf(CommandRec), 0);
      cmdr^[1].LDesc := '(Q)uit back to main menu';
      cmdr^[1].SDesc := '(Q)uit to main';
      cmdr^[1].Keys := 'Q';
      cmdr^[1].CmdType := '-^';
      cmdr^[1].Options := 'MAIN';
      {$I+}
      BlockWrite(MenuFile, menur, SizeOf(menur));
      BlockWrite(MenuFile, cmdr^[1], SizeOf(CommandRec));
      Close(MenuFile);
      {$I-}
    end;
  end;

  { Update LDesc and SDesc for menu_edit. }
  procedure NewCommand(N: Integer);
  begin
    FillChar(cmdr^[N], SizeOf(CommandRec), 0);
    with cmdr^[N] do
    begin
      LDesc := '(XXX)New Telegard command';
      SDesc := '(XXX)New command';
      Keys := 'XXX';
      CmdType := '-L';
    end;
  end;

  { Copy menu and update SelectedFile. }
  procedure CopyMenu;
  var
    Copied, NoSpace: Boolean;  { Copied and no space flag for CopyMenu }
  begin
    SelectedFile := '';
    inputset('`09Copy menu: `1F', SelectedFile, 8,
      ['!', '#'..'&', '(', ')', '-', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
    SelectedFile := EditingMenuPath + SelectedFile + '.MNU';
    if (SelectedFile <> '') and exist(SelectedFile) then
    begin
      Destination := '';
      inputset('`09Copy to menu: `1F', Destination, 8,
      ['!', '#'..'&', '(', ')', '-', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
      Destination := EditingMenuPath + Destination + '.MNU';
      if Destination <> '' then
        if exist(Destination) then
          pausemsg('`0CMenu ' + Destination + ' already exists.')
        else CopyFile(Copied, NoSpace, True, SelectedFile, Destination);
    end;
  end;

  { Delete menu and update SelectedFile. }
  procedure DeleteMenu;
  begin
    SelectedFile := '';
    inputset('`09Delete menu: `1F', SelectedFile, 8,
      ['!', '#'..'&', '(', ')', '-', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
    SelectedFile := EditingMenuPath + allcaps(SelectedFile) + '.MNU';
    Assign(MenuFile, SelectedFile);
    OpenFile(MenuFile, 64, 1);
    if IOResult = 0 then
    begin
      {$I+} Close(MenuFile); {$I-}
      nl;
      sprint('`07Selected menu: `0E' + SelectedFile);
      if pynq('`0CDelete it? [~&Y]: `0B', False) then
      begin
        syslog('* Deleted menu file: "' + SelectedFile + '"');
        Erase(MenuFile);
      end;
    end;
  end;

  { Insert menu and update SelectedFile. }
  procedure InsertMenu;
  begin
    SelectedFile := '';
    inputset('`09Insert menu: `1F', SelectedFile, 8,
      ['!', '#'..'&', '(', ')', '-', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
    SelectedFile := EditingMenuPath + allcaps(SelectedFile) + '.MNU';
    if not exist(SelectedFile) then
    begin
      syslog('* Inserted new menu file: "' + SelectedFile + '"');
      CreateMenuFile(SelectedFile);
    end;
  end;

  { Update SelectedFile and MenuName for menu_edit. }
  procedure ModifyMenu;
  var
    I, Count, J: Integer;  { I, count and j for ModifyMenu }
    Choice: Char;  { Selected option }
    DeleteIndex, Reserved: Byte;  { Delete index and reserved for ModifyMenu }

    { Remove command. }
    procedure RemoveCommand(N: Integer);
    var
      I: Integer;
    begin
      if (N >= 1) and (N <= noc) then
      begin
        for I := N + 1 to noc do cmdr^[I - 1] := cmdr^[I];
        Dec(noc);
      end;
    end;

    { Insert command using NewCommand. }
    procedure InsertCommand(N: Integer);
    var
      I: Integer;
      Reserved: astr;  { Reserved storage }
    begin
      if (N >= 1) and (N <= noc + 1) and (noc < maxmenucmds) then
      begin
        Inc(noc);
        if N <> noc then
          for I := noc downto N do cmdr^[I] := cmdr^[I - 1];
        NewCommand(N);
      end;
    end;

    { Move command and update Source. }
    procedure MoveCommand;
    var
      FromEntry, ToEntry, Source: Integer;  { From entry, to entry and source for MoveCommand }
    begin
      if inuq('`09Move which menu entry (1-~&2): `0B', FromEntry, 1, noc) then
      begin
        if inuq('`09Move before which entry (1-~&2): `0B', ToEntry, 1, noc + 1) then
          if (ToEntry <> FromEntry) and (FromEntry + 1 <> ToEntry) then
          begin
            InsertCommand(ToEntry);
            if ToEntry > FromEntry then Source := FromEntry
            else Source := FromEntry + 1;
            cmdr^[ToEntry] := cmdr^[Source];
            if ToEntry > FromEntry then RemoveCommand(FromEntry)
            else RemoveCommand(FromEntry + 1);
          end;
      end;
    end;

    { Evaluate FlagChar using Enabled. }
    function FlagChar(Enabled: Boolean; C: Char): Char;
    begin
      if Enabled then FlagChar := C else FlagChar := '-';
    end;

    { Display file name. }
    function DisplayFileName(S: String): String;
    begin
      if S = '' then DisplayFileName := '`0C*Internal*`07'
      else DisplayFileName := qstr(S);
    end;

    { Evaluate OptionalValue using qstr. }
    function OptionalValue(S: String): String;
    begin
      if S = '' then OptionalValue := '`0E*None*`07'
      else OptionalValue := qstr(S);
    end;

    { Input type. }
    function InputType: String;
    begin
      if ForceKey in menur.MenuFlags then InputType := 'Single key'
      else if ForceFullLine in menur.MenuFlags then InputType := 'Full line'
      else InputType := 'User setting';
    end;

    { Invert the selected flag. }
    procedure ToggleFlag(Flag: MenuFlag);
    begin
      if Flag in menur.MenuFlags then Exclude(menur.MenuFlags, Flag)
      else Include(menur.MenuFlags, Flag);
    end;

    { Call FlagChar for ModifyMenu. }
    function MenuFlagsText: String;
    begin
      MenuFlagsText := FlagChar(ClrScrBefore in menur.MenuFlags, 'C') +
        FlagChar(DontCenter in menur.MenuFlags, 'D') +
        FlagChar(DontCenterSub in menur.MenuFlags, 'S') +
        FlagChar(NoMenuPrompt in menur.MenuFlags, 'N') +
        FlagChar(ForcePause in menur.MenuFlags, 'P') +
        FlagChar(AutoTime in menur.MenuFlags, 'T');
    end;

  begin
    SelectedFile := '';
    inputset('`09Modify menu: `1F', SelectedFile, 8,
      ['!', '#'..'&', '(', ')', '-', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
    Assign(MenuFile, EditingMenuPath + SelectedFile + '.MNU');
    {$I+} OpenFile(MenuFile, 64, 1); {$I-}
    if IOResult <> 0 then Exit;
    {$I+} Close(MenuFile); {$I-}
    MenuName := SelectedFile;
    MenuOverridePath := EditingMenuPath + MenuName + '.MNU';
    if not ReadMenuFile then Exit;
    repeat
      if Choice <> '?' then
      begin
        sysophead('Menu Editor - Editing ' + MenuName + '.MNU');
        abort := False;
        if EditingMenuHeader then
        begin
          if not abort then
          begin
            dotitles(True);
            menuprompt;
            nl;
            nl;
            printopt('1. Menu titles', '');
            printopt('2. Menu prompt', '');
            printopt('3. File display   Normal- ' + DisplayFileName(menur.DispFile) +
              ' / Extended- ' + DisplayFileName(menur.HelpFile), '');
            printopt('4. ACS required   ', qstr(menur.MenuACS));
            printopt('5. Password       ', OptionalValue(menur.Password));
            printopt('6. Fallback       ', OptionalValue(menur.Fallback));
            printopt('7. Display menu   ', MenuDisplayNames[menur.HelpLevel]);
            printopt('8. Display info   ', cstrl(menur.Columns) + ' columns, ' +
              cstrl(menur.Colours[1]) + '/' + cstrl(menur.Colours[2]) +
              '/' + cstrl(menur.Colours[3]));
            printopt('9. Input type     ', InputType);
            printopt('A. Flags          ', MenuFlagsText);
            printopt('B. Use global     ', syn(menur.Global));
            printopt('C. Node status    ',
              aonoff(menur.NodeStat = '', LangStr(6), qstr(menur.NodeStat)));
          end;
        end
        else ListMenuCommands;
      end;
      nl;
      lprompt('`09Menu editor (?=help) : `0B');
      if EditingMenuHeader then onek(Choice, 'QTS123456789ABC?'#13)
      else onek(Choice, 'QDTIMPS?'#13);
      case Choice of
        '?': begin
               nl;
               keyprompt(22, 11, #13'Redisplay', 'Quit and save');
               keyprompt(22, 11, 'Toggle editing mode', 'Show menu');
               if EditingMenuHeader then keyprompt(22, 11, '#Modify Item', '')
               else
               begin
                 keyprompt(22, 11, 'Delete command', 'Modify command');
                 keyprompt(22, 11, 'Insert command', 'Position command');
               end;
             end;
        'D': if iniq('`09Delete which menu entry (~&1-~&2): `0B', DeleteIndex, 1, noc) then
               RemoveCommand(DeleteIndex);
        'I': if noc < maxmenucmds then
               begin
                 if inuq('`09Insert before which entry (1-~&2): `0B', I, 1, noc + 1) then
                   if inuq('`09Insert how many entries (1-~&2)? [1]: `0B', Count, 0, maxmenucmds - noc) then
                     for J := 1 to Count do InsertCommand(I)
                   else InsertCommand(I);
               end
               else pausemsg('`0CYou already have ' + cstrl(maxmenucmds) +
                 ' commands, delete some to make room.');
        'S': begin
               StrUtil.Cls;
               nl;
               if pynq('`0CDisplay normal menu? [~&Y]: `0B', True) then genericmenu(2)
               else genericmenu(3);
               pausemsg('');
             end;
        'M': EditMenuCommand(MenuName);
        'P': MoveCommand;
        'T': EditingMenuHeader := not EditingMenuHeader;
        '9': begin
               nl;
               sprint('1. Single key');
               sprint('2. Full line');
               sprint('3. User setting');
               nl;
               lprompt('`09Menu prompt input type: `0B');
               onek(Choice, '123'#13);
               case Choice of
                 '1': menur.MenuFlags := (menur.MenuFlags + [ForceKey]) - [ForceFullLine];
                 '2': menur.MenuFlags := (menur.MenuFlags - [ForceKey]) + [ForceFullLine];
                 '3': menur.MenuFlags := menur.MenuFlags - [ForceKey, ForceFullLine];
               end;
               Choice := #0;
             end;
        'B': menur.Global := not menur.Global;
        'C': if pynq('`0CUpdate node status on entry to this menu? [~&Y]: `0B', False) then
               input('~SM`09Enter node status text: `0E', menur.NodeStat, 36, 0, 6)
             else menur.NodeStat := '';
        '1': begin
               nl;
               sprint('Three title lines can be defined.  Leave undesired title lines blank');
               sprint('(with an empty field).  MCI codes are available in these titles.');
               for I := 1 to 3 do
               begin
                 nl;
                 sprint('`0EMenu title #' + cstrl(I));
                 nl;
                 input('', menur.MenuTitle[I], 100, 0, 6);
               end;
             end;
        '3': begin
               nl;
               sprint('`0EUse @S for SL level menus controlled by security level.');
               sprint('Enter blank filename to use internal menu generation.');
               nl;
               inputset('`09Normal menu filename: `1F', menur.DispFile, 12,
      ['!', '#'..'&', '(', ')', '-'..'.', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
               inputset('`09Extended menu filename: `1F', menur.HelpFile, 12,
      ['!', '#'..'&', '(', ')', '-'..'.', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
               nl;
             end;
        '2': begin
               nl;
               sprint('`0EMenu Prompt');
               sprint('`09Current  : `07' + menur.Prompt + '`07 ');
               input('', menur.Prompt, 120, 0, 6);
             end;
        '4': inputdefault('`09Enter menu ACS: `1F', menur.MenuACS);
        '5': input('`09Enter password: `1F', menur.Password, 15, 1, 0);
        '6': inputset('`09Enter fallback menu: `1F', menur.Fallback, 8,
      ['!', '#'..'&', '(', ')', '-', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
        '7': begin
               nl;
               for I := 0 to 3 do keyprompt(25, 11, cstrl(I) + MenuDisplayNames[I], '');
               nl;
               lprompt('`09Display menu type: `0B');
               onek(Choice, '0123'#13);
               if value(Choice) <> menur.HelpLevel then menur.HelpLevel := value(Choice);
               Choice := #0;
             end;
        '8': begin
               repeat
                 nl;
                 printopt('C. Generic columns      ', cstrl(menur.Columns));
                 printopt('1. Bracket colour       ',
                   colorcode(menur.Colours[1]) + colorname(menur.Colours[1]));
                 printopt('2. Command colour       ',
                   colorcode(menur.Colours[2]) + colorname(menur.Colours[2]));
                 printopt('3. Description colour   ',
                   colorcode(menur.Colours[3]) + colorname(menur.Colours[3]));
                 nl;
                 lprompt('`09Select (C,1-3,S=Show,Q=Quit) : `0B');
                 onek(Choice, 'QCS123'#13);
                 nl;
                 case Choice of
                   'S': genericmenu(2);
                   'C': ini('`09Number of columns in generic menu (1-7): `1F', menur.Columns, 1, 7);
                   '1': inputcolor('`07Generic menu bracket colour:', menur.Colours[1]);
                   '2': inputcolor('`07Generic menu command colour:', menur.Colours[2]);
                   '3': inputcolor('`07Generic menu description colour:', menur.Colours[3]);
                 end;
               until (Choice = 'Q') or (Choice = #13) or HangUp;
               Choice := #0;
             end;
        'A': begin
               repeat
                 nl;
                 lprompt('`09Toggle menu flags?  ?=List <ENTER>=Quit [' + MenuFlagsText + ']: `0B');
                 onek(Choice, 'CDSNPT?'#13);
                 case Choice of
                   '?': begin
                          nl;
                          keyprompt(30, 11, 'Clear screen before menu', 'PForce pause before display');
                          keyprompt(30, 11, 'Do not center menu titles', 'SDo not center sub titles');
                          keyprompt(30, 11, 'No menu prompt display', 'Time-left display');
                        end;
                   'C': ToggleFlag(ClrScrBefore);
                   'D': ToggleFlag(DontCenter);
                   'S': ToggleFlag(DontCenterSub);
                   'N': ToggleFlag(NoMenuPrompt);
                   'P': ToggleFlag(ForcePause);
                   'T': ToggleFlag(AutoTime);
                 end;
               until (Choice = #13) or HangUp;
               Choice := #0;
             end;
      end;
    until (Choice = 'Q') or HangUp;
    nl;
    sprompt('`07Saving menu . . . ');
    WriteMenuFile;
    sprint('`07*`0EDONE`07*');
  end;

begin
  FillChar(HelpEntry, SizeOf(HelpEntry), 0);
  Previous := MenuOverridePath;
  EditingMenuPath := CurLanguage.menuspath;
  if EditingMenuPath = '' then EditingMenuPath := Config.MenuPath;
  repeat
    abort := False;
    if Key <> '?' then
    begin
      if EditingMenuPath = Config.MenuPath then SelectedFile := 'Default'
      else if (EditingMenuPath <> '') and (EditingMenuPath = CurLanguage.menuspath) then
        SelectedFile := 'Language:' + CurLanguage.FileName
      else SelectedFile := 'Other';
      sysophead('Menu Editor - Menu path ' + EditingMenuPath + ' (' + SelectedFile + ')');
      dosdir(EditingMenuPath, '*.mnu', False);
    end;
    nl;
    lprompt('`09Menu editor (?=help) : `0B');
    onek(Key, 'QCDIMR?P'#13);
    case Key of
      '?': begin
             nl;
             keyprompt(19, 11, #13'Redisplay', 'Quit');
             keyprompt(19, 11, 'Copy menu file', 'Modify menu file');
             keyprompt(19, 11, 'Delete menu file', 'Path switch');
             keyprompt(19, 11, 'Insert menu file', '');
           end;
      'C': CopyMenu;
      'D': DeleteMenu;
      'I': InsertMenu;
      'M': ModifyMenu;
      'P': begin
             nl;
             setc(7);
             sprint('(1) Language menu path ' + aonoff(CurLanguage.menuspath = '',
               '`0B=Default path', qstr(CurLanguage.menuspath)));
             sprint('(2) Default menu path  ' + qstr(Config.MenuPath));
             sprint('(3) Other path');
             getselection(Key, 'Q123'#13);
             case Key of
               '1': if CurLanguage.menuspath <> '' then EditingMenuPath := CurLanguage.menuspath
                    else EditingMenuPath := Config.MenuPath;
               '2': EditingMenuPath := Config.MenuPath;
               '3': inputpath('`07Enter menu editing path:~SM`09:`1F', EditingMenuPath, 70, True);
             end;
           end;
    end;
  until (Key = 'Q') or HangUp;
  MenuOverridePath := Previous;
  if MenuOverridePath <> '' then LoadMenu(True);
end;

end.
