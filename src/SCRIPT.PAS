unit Script;

{ Telegard script interpreter and variable expansion. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

type
  ScriptFieldString = String[70];
  PScriptFieldString = ^ScriptFieldString;
  PScriptNumber = ^LongInt;
  PScriptChar = ^Char;
  PScriptBoolean = ^Boolean;

  { A variable and its typed storage. }
  PScriptField = ^ScriptField;
  ScriptField = packed record
    Name: String[15];  { +0x00 Name in ScriptField }
    Next: PScriptField;  { +0x10 Next in ScriptField }
    case Kind: Byte of
      0: (StringValue: PScriptFieldString);
      1: (NumberValue: PScriptNumber);
      2: (CharValue: PScriptChar);
      3: (BooleanValue: PScriptBoolean);
  end;
  PScriptState = ^ScriptState;
  ScriptState = packed record
    LabelName, ScriptName: String[12];  { +0x00 Label name and script name in ScriptState }
    Fields: PScriptField;  { +0x1A Fields in ScriptState }
    Arguments: String[100];  { Arguments in ScriptState }
    ScriptPath: String[100];  { Script path in ScriptState }
    OutputName: String[100];  { Output name in ScriptState }
    SourceFile: File;  { Source file in ScriptState }
    OutputFile: Text;  { Output file in ScriptState }
    Failed, Announce: Boolean;  { Failed and announce flag in ScriptState }
    CallDepth: Byte;  { Call depth in ScriptState }
    ReturnOffset: array[1..10] of Word;  { Return offset entries in ScriptState }
    IfDepth: Byte;  { If depth in ScriptState }
    IfPass: array[1..20] of Boolean;  { If pass entries in ScriptState }
    Input: BufferedFileRead;  { Input in ScriptState }
  end;
  ScriptErrorText = String[120];

const
  ScriptCommands: array[1..40] of String[11] = (
    'ACS', 'PAUSE', 'CLS', 'COMMANDLINE', 'RETURN', 'FILECLOSE',
    'FILEDISPLAY', 'FILEERASE', 'FILEEXIST', 'FILEOPEN', 'FILECREATE',
    'FILEPUT', 'GET', 'JUMP', 'HANGUP', 'IF', 'IFNOT', 'MENU', 'PUT',
    'PUTNL', 'NL', 'NOYES', 'PAGEUSER', 'VARIABLE', 'YESNO', 'ENDIF',
    'VALIDATE', 'ENDSCRIPT', 'INCREMENT', 'DECREMENT', 'COMMENT',
    'KEYPRESSED', 'FLUSH', 'SCRIPT', 'JE', 'JNE', 'CALL', 'ELSE',
    'TRANSLATE', 'RANDOM');

procedure ReportScriptError(State: PScriptState; S: ScriptErrorText);
procedure AssignScriptField(Field: PScriptField; S: String);
procedure AddScriptField(var State: PScriptState; Name: String; Kind: Byte; Value: String);
function ScriptFieldText(Field: PScriptField): String;
function FindScriptField(State: PScriptState; Name: String): PScriptField;
function DecodeScriptEscapes(S: String): String;
function ExpandScriptVariables(State: PScriptState; S: String): String;
function ExpandScriptArguments(State: PScriptState; S: String): String;
function ExpandScriptText(State: PScriptState; S: String): String;
function TakeScriptWord(var S: String): String;
function TakeQuotedScriptText(var S: String): String;
function ScriptCommandNumber(S: String): Byte;
procedure JumpScriptLabel(State: PScriptState; Command, Spec: ScriptErrorText);
procedure ProcessScriptCommand(State: PScriptState; S: String; Mode: Byte);
procedure runscript(S: String; B: Boolean); { $2880 }

implementation

uses
  SYSOP7, FileUtil, Crt, Fossil, Common3, Menus, SysOp3;

{ Call lprintn and lprint from ReportScriptError. }
procedure ReportScriptError(State: PScriptState; S: ScriptErrorText);
begin
  if not State^.Failed then
  begin
    lprintn(472);
    lprint(S);
  end;
  State^.Failed := True;
end;

{ Store the supplied value in the selected script field. }
procedure AssignScriptField(Field: PScriptField; S: String);
begin
  case Field^.Kind of
    0: Field^.StringValue^ := Copy(S, 1, 70);
    1: Field^.NumberValue^ := value(S);
    2: if Length(S) > 0 then Field^.CharValue^ := S[1]
       else Field^.CharValue^ := ' ';
    3: Field^.BooleanValue^ := S[1] = 'Y';
  end;
end;

{ Add script field using AssignScriptField. }
procedure AddScriptField(var State: PScriptState; Name: String; Kind: Byte; Value: String);
var
  Previous, Field: PScriptField;  { Previous and field for AddScriptField }
begin
  if State^.Fields = nil then
  begin
    New(Field);
    State^.Fields := Field;
  end
  else
  begin
    Field := State^.Fields;
    while Field <> nil do
    begin
      Previous := Field;
      Field := Field^.Next;
    end;
    New(Field);
    Previous^.Next := Field;
  end;
  if Field <> nil then
  begin
    Field^.Name := Name;
    Field^.Kind := Kind;
    Field^.Next := nil;
    case Field^.Kind of
      0: New(Field^.StringValue);
      1: New(Field^.NumberValue);
      2: New(Field^.CharValue);
      3: New(Field^.BooleanValue);
    end;
    AssignScriptField(Field, Value);
  end
  else ReportScriptError(State, LangStr(473));
end;

{ Evaluate ScriptFieldText using Field and Kind. }
function ScriptFieldText(Field: PScriptField): String;
begin
  case Field^.Kind of
    0: ScriptFieldText := Field^.StringValue^;
    1: ScriptFieldText := cstrl(Field^.NumberValue^);
    2: ScriptFieldText := Field^.CharValue^;
    3: ScriptFieldText := allcaps(syn(Field^.BooleanValue^));
  end;
end;

{ Look up the requested script field. }
function FindScriptField(State: PScriptState; Name: String): PScriptField;
var
  Cursor, Found: PScriptField;  { Cursor and found for FindScriptField }
begin
  Name := allcaps(Name);
  Found := nil;
  Cursor := State^.Fields;
  while (Cursor <> nil) and (Found = nil) do
  begin
    if Cursor^.Name = Name then Found := Cursor
    else Cursor := Cursor^.Next;
  end;
  FindScriptField := Found;
end;

{ Return the result of Copy. }
function DecodeScriptEscapes(S: String): String;
var
  Index, Written, Last: Integer;  { Index, written and last for DecodeScriptEscapes }
begin
  Written := 0;
  Index := 1;
  Last := Length(S);
  while Index <= Last do
  begin
    Inc(Written);
    S[Written] := S[Index];
    if (S[Index] = '^') and (Index < Last) then
    begin
      Inc(Index);
      case S[Index] of
        '^': ;
        'M': S[Written] := #13;
        '_': S[Written] := ' ';
        '[': S[Written] := #26;
      else
        Dec(Written);
      end;
    end;
    Inc(Index);
  end;
  DecodeScriptEscapes := Copy(S, 1, Written);
end;

{ Expand script variables and update Start. }
function ExpandScriptVariables(State: PScriptState; S: String): String;
var
  Start, SavedStart: Integer;  { Start and saved start for ExpandScriptVariables }
  Field: PScriptField;  { Field from FindScriptField }
  Name: String;  { Name for ExpandScriptVariables }
begin
  Start := Pos('$', S);
  if Start = 0 then ExpandScriptVariables := S
  else
  begin
    SavedStart := Start;
    if S[Start + 1] = '$' then
      ExpandScriptVariables := Copy(S, 1, Start) + ExpandScriptVariables(State, Copy(S, Start + 2, 255))
    else if Pos('$', Copy(S, Start + 1, 255)) > 0 then
    begin
      Name := Copy(S, Start + 1, 255);
      Delete(Name, Pos('$', Name), 255);
      Field := FindScriptField(State, Name);
      if Field <> nil then
        ExpandScriptVariables := Copy(S, 1, Start - 1) + ScriptFieldText(Field) +
          ExpandScriptVariables(State, Copy(S, Start + 2 + Length(Name), 255))
      else
        ExpandScriptVariables := Copy(S, 1, Start + 1 + Length(Name)) +
          ExpandScriptVariables(State, Copy(S, Start + 2 + Length(Name), 255));
    end
    else
      ExpandScriptVariables := Copy(S, 1, Start) + ExpandScriptVariables(State, Copy(S, Start + 1, 255));
  end;
end;

{ Expand script arguments and update Start. }
function ExpandScriptArguments(State: PScriptState; S: String): String;
var
  Start, NameLength, Number: Integer;  { Start, name length and number for ExpandScriptArguments }
  Name: String;  { Name for ExpandScriptArguments }
begin
  Start := Pos('@', S);
  if Start = 0 then ExpandScriptArguments := S
  else if S[Start + 1] = '@' then
    ExpandScriptArguments := Copy(S, 1, Start) + ExpandScriptArguments(State, Copy(S, Start + 2, 255))
  else if Pos('@', Copy(S, Start + 1, 255)) > 0 then
  begin
    Name := Copy(S, Start + 1, 255);
    Delete(Name, Pos('@', Name), 255);
    Number := value(Name);
    if (Number > 0) or (Name = '*') then
    begin
      NameLength := Length(Name);
      if Name = '*' then Name := State^.Arguments
      else Name := extractword(State^.Arguments, Number);
      ExpandScriptArguments := Copy(S, 1, Start - 1) + Name +
        ExpandScriptArguments(State, Copy(S, Start + 2 + NameLength, 255));
    end
    else
      ExpandScriptArguments := Copy(S, 1, Start - 1) +
        ExpandScriptArguments(State, Copy(S, Start + 2 + Length(Name), 255));
  end
  else
    ExpandScriptArguments := Copy(S, 1, Start) + ExpandScriptArguments(State, Copy(S, Start + 1, 255));
end;

{ Expand script text. }
function ExpandScriptText(State: PScriptState; S: String): String;
begin
  S := DecodeScriptEscapes(S);
  S := mci(S);
  S := ExpandScriptVariables(State, S);
  S := ExpandScriptArguments(State, S);
  ExpandScriptText := S;
end;

{ Return WordText after calling Delete. }
function TakeScriptWord(var S: String): String;
var
  WordText: String;  { Word text for TakeScriptWord }
  Index: Integer;  { Index into S }
begin
  while (Length(S) > 0) and (S[1] = ' ') do Delete(S, 1, 1);
  WordText := '';
  if Length(S) > 0 then
  begin
    Index := 0;
    WordText := '';
    repeat
      Inc(Index);
      if S[Index] <> ' ' then WordText := WordText + S[Index];
    until (Index = Length(S)) or (S[Index] = ' ');
    Delete(S, 1, Index);
  end;
  TakeScriptWord := WordText;
end;

{ Consume the quoted text from the script input. }
function TakeQuotedScriptText(var S: String): String;
var
  Value: String;  { Value for TakeQuotedScriptText }
  Index: Integer;  { Index into S }
begin
  while (Length(S) > 0) and (S[1] <> '"') do Delete(S, 1, 1);
  Delete(S, 1, 1);
  Value := '';
  if Length(S) > 0 then
  begin
    Index := 1;
    while Index <= Length(S) do
    begin
      if S[Index] <> '"' then
      begin
        Value := Value + S[Index];
        Inc(Index);
      end
      else if (Index = Length(S)) or (S[Index + 1] <> '"') then
        Index := Length(S) + 1
      else
      begin
        Value := Value + S[Index];
        Inc(Index, 2);
      end;
    end;
    Delete(S, 1, Length(Value) + 1);
  end;
  TakeQuotedScriptText := Value;
end;

{ Resolve the script command to its numeric identifier. }
function ScriptCommandNumber(S: String): Byte;
var
  Index: Integer;  { Index into ScriptCommands }
begin
  Index := 1;
  while (Index <= 40) and (ScriptCommands[Index] <> S) do Inc(Index);
  ScriptCommandNumber := Index;
end;

{ Update Spec during JumpScriptLabel. }
procedure JumpScriptLabel(State: PScriptState; Command, Spec: ScriptErrorText);
begin
  Spec := allcaps(TakeScriptWord(Spec));
  if Spec <> '' then State^.LabelName := Spec
  else ReportScriptError(State, LangStr(476) + '"' + Command + '".');
  {$I+} Seek(State^.SourceFile, 0); {$I-}
  State^.Input.Count := 1;
  State^.Input.Position := 2;
end;

{ Process script command and update Args. }
procedure ProcessScriptCommand(State: PScriptState; S: String; Mode: Byte);
var
  Command, Args, First, Second: String;  { Command, args, first and second for ProcessScriptCommand }
  Answer: Boolean;  { Answer flag for ProcessScriptCommand }
  Padding: Byte; { Retained in the retail stack frame. }
  Number, MatchIndex: Integer;  { Number and match index for ProcessScriptCommand }
  Field: PScriptField;  { Field from FindScriptField }
  Opcode: Byte;  { Opcode from ScriptCommandNumber }
begin
  Args := S;
  Command := allcaps(TakeScriptWord(Args));
  Opcode := ScriptCommandNumber(Command);
  case Opcode of
    32:
      if Args = '' then ReportScriptError(State, LangStr(476) + '"' + S + '".')
      else if not ScriptInputIdle then ProcessScriptCommand(State, Args, 2);
    33:
      begin
        while KeyPressed do Number := Ord(ReadKey);
        Com_Flush_Rx;
      end;
    1:
      begin
        First := TakeScriptWord(Args);
        if First = '' then ReportScriptError(State, LangStr(476) + '"' + S + '".')
        else if aacs(First) then ProcessScriptCommand(State, Args, 2);
      end;
    2: pausescr;
    3: cls;
    4:
      begin
        Args := TakeQuotedScriptText(Args);
        WriteConsoleText(Args);
      end;
    5:
      if State^.CallDepth = 0 then ReportScriptError(State, LangStr(477))
      else
      begin
        {$I+} Seek(State^.SourceFile, State^.ReturnOffset[State^.CallDepth]); {$I-}
        State^.Input.Count := 1;
        State^.Input.Position := 2;
        Dec(State^.CallDepth);
      end;
    37:
      if State^.CallDepth = 10 then ReportScriptError(State, LangStr(474))
      else
      begin
        Inc(State^.CallDepth);
        {$I+}
        State^.ReturnOffset[State^.CallDepth] :=
          FilePos(State^.SourceFile) - State^.Input.Count + State^.Input.Position;
        {$I-}
        JumpScriptLabel(State, S, Args);
      end;
    26:
      if State^.IfDepth = 0 then ReportScriptError(State, LangStr(478))
      else Dec(State^.IfDepth);
    6:
      begin
        {$I+} Close(State^.OutputFile); {$I-}
        State^.OutputName := '';
      end;
    7:
      begin
        Args := ExpandScriptText(State, TakeScriptWord(Args));
        if Args <> '' then printf(Args);
      end;
    8:
      if Args <> '' then
      begin
        Args := ExpandScriptText(State, TakeScriptWord(Args));
        if Pos('\', Args) = 0 then Args := ConfigDir + '\' + Args;
        kill(Args);
      end
      else ReportScriptError(State, LangStr(476) + '"' + S + '".');
    9:
      if Pos(' ', Args) > 0 then
      begin
        First := ExpandScriptText(State, TakeScriptWord(Args));
        if Pos('\', First) = 0 then First := ConfigDir + '\' + First;
        if exist(First) then ProcessScriptCommand(State, Args, 2);
      end
      else ReportScriptError(State, LangStr(476) + '"' + S + '".');
    10, 11:
      if State^.OutputName = '' then
      begin
        Args := ExpandScriptText(State, TakeScriptWord(Args));
        if Pos('\', Args) = 0 then Args := ConfigDir + '\' + Args;
        Assign(State^.OutputFile, Args);
        if Opcode = 10 then Append(State^.OutputFile)
        else Rewrite(State^.OutputFile);
        if IOResult = 0 then State^.OutputName := Args
        else if Opcode = 10 then ReportScriptError(State, LangStr(480) + '"' + Args + '".')
        else ReportScriptError(State, LangStr(481) + '"' + Args + '".');
      end
      else ReportScriptError(State, LangStr(479) + '(' + State^.OutputName + ').');
    12:
      if State^.OutputName = '' then ReportScriptError(State, LangStr(480) + '"' + Args + '".')
      else
      begin
        Args := TakeQuotedScriptText(Args);
        Args := ExpandScriptText(State, Args);
        {$I+} WriteLn(State^.OutputFile, Args); {$I-}
      end;
    13:
      begin
        First := allcaps(TakeScriptWord(Args));
        Second := TakeQuotedScriptText(Args);
        Second := ExpandScriptText(State, Second);
        Field := FindScriptField(State, First);
        if Field = nil then ReportScriptError(State, LangStr(482) + '"' + First + '".')
        else case Field^.Kind of
          0:
            begin
              lprompt(Second);
              First := TakeScriptWord(Args);
              if value(First) > 70 then First := '70';
              Second := TakeScriptWord(Args);
              if Second[1] = 'Y' then Number := 1 else Number := 0;
              Second := ExpandScriptText(State, TakeQuotedScriptText(Args));
              sprompt(Field^.StringValue^);
              inputwn1(Field^.StringValue^, Second, value(First), [#32..#254], Byte(Number), 0, False, True);
              nl;
            end;
          1: if inlq(Second, Field^.NumberValue^, 0, MaxLongInt) then ;
          2:
            begin
              lprompt(Second);
              Second := TakeScriptWord(Args);
              Second := DecodeScriptEscapes(Second);
              if Second = '' then Second := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
              onek(Field^.CharValue^, Second);
            end;
        end;
      end;
    14: JumpScriptLabel(State, S, Args);
    15: HangUp := True;
    16, 17, 35, 36:
      begin
        First := TakeQuotedScriptText(Args);
        Second := TakeQuotedScriptText(Args);
        if (First <> '') and (Second <> '') then
        begin
          First := ExpandScriptText(State, First);
          Second := ExpandScriptText(State, Second);
          if (Opcode = 35) or (Opcode = 36) then
          begin
            if ((Opcode = 35) and (First = Second)) or ((Opcode = 36) and (First <> Second)) then
              JumpScriptLabel(State, S, Args);
          end
          else if Mode <> 1 then ReportScriptError(State, LangStr(489))
          else
          begin
            Inc(State^.IfDepth);
            State^.IfPass[State^.IfDepth] :=
              ((Opcode = 16) and (First = Second)) or ((Opcode = 17) and (First <> Second));
          end;
        end
        else ReportScriptError(State, LangStr(476) + '"' + S + '".');
      end;
    38:
      if State^.IfDepth = 0 then ReportScriptError(State, LangStr(478))
      else State^.IfPass[State^.IfDepth] := not State^.IfPass[State^.IfDepth];
    18:
      begin
        Args := ExpandScriptVariables(State, Args);
        Args := ExpandScriptArguments(State, Args);
        Answer := False;
        domenucommand(Answer, Args, Second);
      end;
    19, 20:
      begin
        Args := TakeQuotedScriptText(Args);
        Args := ExpandScriptText(State, Args);
        sprompt(Args);
        if Opcode = 20 then nl;
      end;
    21: nl;
    22, 25:
      begin
        Answer := Opcode = 25;
        First := TakeScriptWord(Args);
        Second := TakeQuotedScriptText(Args);
        Field := FindScriptField(State, First);
        if Field <> nil then
        begin
          case Field^.Kind of
            0: Field^.StringValue^ :=
                 allcaps(syn(pynq(ExpandScriptText(State, Second), Answer)));
            3: Field^.BooleanValue^ := pynq(ExpandScriptText(State, Second), Answer);
          else
            ReportScriptError(State, LangStr(483));
          end;
        end
        else ReportScriptError(State, LangStr(482) + '"' + First + '".');
      end;
    23:
      repeat
        outchar(#7);
        WriteConsoleText(' Paging user . . . ' + '');
        Delay(100);
        WriteConsoleText('' + '');
        checkhangup;
      until HangUp or not ScriptInputIdle;
    24:
      begin
        First := allcaps(TakeScriptWord(Args));
        Second := allcaps(TakeScriptWord(Args));
        Args := ExpandScriptText(State, TakeQuotedScriptText(Args));
        Field := FindScriptField(State, First);
        if Field = nil then
        begin
          if Second = 'STRING' then AddScriptField(State, First, 0, Args)
          else if Second = 'INTEGER' then AddScriptField(State, First, 1, Args)
          else if Second = 'CHAR' then AddScriptField(State, First, 2, Args)
          else if Second = 'BOOLEAN' then AddScriptField(State, First, 3, Args)
          else ReportScriptError(State, LangStr(484) + '"' + Second + '"!');
        end
        else ReportScriptError(State, LangStr(485) + '"' + Args + '".');
      end;
    27:
      begin
        Args := TakeScriptWord(Args);
        if (Length(Args) > 0) and (Args[1] in ['A'..'Z']) then
        begin
          ReadValidationLevel(Args[1]);
          if CurrentLevel.Desc <> '' then
          begin
            autoval(ThisUser, CurrentUserNum, True, Args[1]);
            topscr;
            syslog(' User level upgraded to ' + Args[1] + ' ' + CurrentLevel.Desc);
          end
          else syslog(' Validation level ' + Args[1] + ' does not exist.');
        end
        else ReportScriptError(State, LangStr(486));
      end;
    28: State^.Failed := True;
    29, 30:
      begin
        First := allcaps(TakeScriptWord(Args));
        Second := TakeScriptWord(Args);
        Second := ExpandScriptText(State, Second);
        Field := FindScriptField(State, First);
        if Field = nil then ReportScriptError(State, LangStr(482) + '"' + First + '".')
        else if Field^.Kind <> 1 then ReportScriptError(State, LangStr(487))
        else
        begin
          if Second = '' then Number := 1 else Number := value(Second);
          if Opcode = 29 then Inc(Field^.NumberValue^, Number)
          else Dec(Field^.NumberValue^, Number);
        end;
      end;
    34: runscript(ExpandScriptText(State, Args), True);
    31:
      begin
        Args := ExpandScriptText(State, Args);
        ThisUser.Comment := Args;
      end;
    39:
      begin
        First := TakeScriptWord(Args);
        Field := FindScriptField(State, First);
        if Field = nil then ReportScriptError(State, LangStr(482) + '"' + First + '".')
        else if Field^.Kind = 0 then
        begin
          First := ExpandScriptText(State, TakeQuotedScriptText(Args));
          Second := TakeQuotedScriptText(Args);
          Args := TakeQuotedScriptText(Args);
          for Number := 1 to Length(First) do
          begin
            MatchIndex := Pos(First[Number], Second);
            if MatchIndex > 0 then First[Number] := Args[MatchIndex];
          end;
          AssignScriptField(Field, First);
        end
        else ReportScriptError(State, LangStr(490));
      end;
    40:
      begin
        First := TakeScriptWord(Args);
        Field := FindScriptField(State, First);
        if Field = nil then ReportScriptError(State, LangStr(482) + '"' + First + '".')
        else if Field^.Kind = 1 then
        begin
          First := TakeScriptWord(Args);
          Number := Random(value(First));
          AssignScriptField(Field, cstrl(Number));
        end
        else ReportScriptError(State, LangStr(487));
      end;
  else
    begin
      Args := TakeQuotedScriptText(Args);
      Field := FindScriptField(State, Command);
      if Field <> nil then AssignScriptField(Field, ExpandScriptText(State, Args));
    end;
  end;
end;

{ Update Line and Next during runscript. }
procedure runscript(S: String; B: Boolean);
var
  Line: String;  { Line from TakeScriptWord }
  State: PScriptState;  { State for runscript }
  Next: PScriptField;  { Next for runscript }

  { Read a line of text. }
  procedure ReadLine(var Dest: String);
  var
    Ch: Char;
  begin
    Dest := '';
    while ReadBufferedChar(State^.SourceFile, State^.Input, Ch) do
    begin
      if Ch = #13 then Break;
      if (Ch <> #10) and (Ch <> #26) then Dest := Dest + Ch;
    end;
  end;

begin
  New(State);
  if State = nil then
  begin
    lprintn(488);
    syslog('Unable to allocate memory for script reference file.' + '');
  end
  else
  begin
    FillChar(State^, SizeOf(State^), 0);
    State^.Fields := nil;
    Line := TakeScriptWord(S);
    Line := stripext(Line);
    State^.Announce := Line[Length(Line)] <> '*';
    if not State^.Announce then Delete(Line, Length(Line), 1);
    State^.ScriptName := Line;
    State^.Arguments := S;
    if CurLanguage.TextPath <> '' then
    begin
      if exist(CurLanguage.TextPath + Line + '.SCR') then
        State^.ScriptPath := CurLanguage.TextPath + Line + '.SCR'
      else if CurLanguage.CheckText then
        if exist(Config.TextPath + Line + '.SCR') then
          State^.ScriptPath := Config.TextPath + Line + '.SCR';
    end
    else if exist(Config.TextPath + Line + '.SCR') then
      State^.ScriptPath := Config.TextPath + Line + '.SCR';

    if (State^.ScriptPath = '') or not exist(State^.ScriptPath) then
    begin
      if B then syslog('Script file "' + Line + '" not found.');
      if B then lprint(LangStr(470) + '"' + Line + '".');
    end
    else
    begin
      if State^.Announce then
        syslog('Script "' + Line + aonoff(S <> '', ' ' + S, '' + '') + '".');
      State^.Input.Count := 1;
      State^.Input.Position := 2;
      Assign(State^.SourceFile, State^.ScriptPath);
      OpenFile(State^.SourceFile, 64, 1);
      while ((State^.Input.Count <> 0) and not State^.Failed) and not HangUp do
      begin
        ReadLine(Line);
        Line := ltrim(Line);
        if Length(Line) > 0 then
          if Line[1] <> ';' then
            if State^.LabelName <> '' then
            begin
              if Line[1] = ':' then
                if allcaps(rtrim(Copy(Line, 1, 13))) = ':' + State^.LabelName then
                begin
                  State^.LabelName := '';
                  State^.IfDepth := 0;
                end;
            end
            else if (State^.IfDepth = 0) or State^.IfPass[State^.IfDepth] then
              ProcessScriptCommand(State, Line, 1)
            else if (allcaps(extractword(trim(Line), 1)) = 'IF') or
                    (allcaps(extractword(trim(Line), 1)) = 'IFNOT') then
            begin
              Inc(State^.IfDepth);
              State^.IfPass[State^.IfDepth] := False;
            end
            else if allcaps(extractword(trim(Line), 1)) = 'ELSE' then
            begin
              if State^.IfDepth = 0 then ReportScriptError(State, LangStr(478))
              else if State^.LabelName = '' then
                State^.IfPass[State^.IfDepth] := not State^.IfPass[State^.IfDepth];
            end
            else if allcaps(trim(Line)) = 'ENDIF' then
            begin
              if State^.IfDepth = 0 then ReportScriptError(State, LangStr(478))
              else Dec(State^.IfDepth);
            end;
      end;
      if State^.LabelName <> '' then
        ReportScriptError(State, LangStr(475) + '"' + State^.LabelName + '".');
      {$I+} Close(State^.SourceFile); {$I-}
    end;
    while State^.Fields <> nil do
    begin
      Next := State^.Fields^.Next;
      case State^.Fields^.Kind of
        0: Dispose(State^.Fields^.StringValue);
        1: Dispose(State^.Fields^.NumberValue);
        2: Dispose(State^.Fields^.CharValue);
        3: Dispose(State^.Fields^.BooleanValue);
      end;
      Dispose(State^.Fields);
      State^.Fields := Next;
    end;
    Dispose(State);
  end;
end;

end.
