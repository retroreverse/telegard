unit Groups;

{ Conference selection, keyboard macros, and access-flag command handling. }
{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, Fossil;

procedure groupchange(S: String);
procedure readinmacros;
procedure mmacro;
procedure showmacro(S: String);
procedure inmacro(var Macro: String; Limit: Byte; StopKey: Char; var Changed: Boolean);
procedure setflags(FlagSet: Byte; S: String);
procedure sysopstatus;

implementation
uses DOORS;


procedure readinmacros;
var
  I: Integer;
begin
  for I := 1 to 4 do Macros.SMacro[I] := '';
  if ThisUser.MacroPtr <> -1 then
  begin
    OpenFile(MacroFile, $40, SizeOf(MacroRec));
    {$I+}
    if FileSize(MacroFile) > ThisUser.MacroPtr then
    begin
      Seek(MacroFile, ThisUser.MacroPtr);
      Read(MacroFile, Macros);
      if Macros.UserID <> ThisUser.UserID then
      begin
        ThisUser.MacroPtr := -1;
        for I := 1 to 4 do Macros.SMacro[I] := '';
      end;
    end
    else ThisUser.MacroPtr := -1;
    Close(MacroFile);
    {$I-}
  end;
end;

procedure showmacro(S: String);
var
  I: Integer;
begin
  sprompt('`0E"`07');
  for I := 1 to Length(S) do
    if S[I] >= ' ' then sprompt(S[I])
    else sprompt('`0B^' + Chr(Ord(S[I]) + 64) + '`07');
  sprint('`0E"');
end;

procedure inmacro(var Macro: String; Limit: Byte; StopKey: Char; var Changed: Boolean);
var
  S: String;
  Ch: Char;
  Posn: Byte;
  Finished: Boolean;
begin
  S := '';
  buf := '';
  Posn := 1;
  setparam(3, cstrl(Limit));
  lprintn($6D7);
  Finished := False;
  while (not Finished) and (not HangUp) do
  begin
    COMMON.getkey(Ch);
    if Ch = #8 then
    begin
      if Posn > 1 then
      begin
        sprompt(#8' '#8);
        Dec(Posn);
        if S[Posn] < ' ' then sprompt(#8' '#8);
      end;
    end
    else if Ch = StopKey then Finished := True
    else if (Posn <= Limit) and (Ch <> #0) then
      if Ch in [#32..#255] then
      begin
        outchar(Ch);
        S[Posn] := Ch;
        Inc(Posn);
      end
      else if Ch in [#1..#7, #9..#14, #16..#31] then
          begin
            if Ch = #13 then nl
            else sprompt('`0B^' + Chr(Ord(Ch) + 64) + '`07');
            S[Posn] := Ch;
            Inc(Posn);
          end;
  end;
  S[0] := Chr(Posn - 1);
  lprintn($6D9);
  showmacro(S);
  nl;
  Com_Flush_Rx;
  if pynq(LangStr($6DA), False) then
  begin
    Macro := S;
    lprintn($6DB);
    Changed := True;
  end
  else lprintn($6DC);
end;

procedure mmacro;
var
  Key: Char;
  Done, Changed: Boolean;

  procedure ShowMacros;
  var
    I: Integer;
  begin
    lprintn($6D6);
    for I := 1 to 4 do
    begin
      nl;
      case I of
        1: sprompt('`0ECTRL-D: ');
        2: sprompt('`0ECTRL-E: ');
        3: sprompt('`0ECTRL-F: ');
        4: sprompt('`0ECTRL-R: ');
      end;
      showmacro(Macros.SMacro[I]);
    end;
  end;

  procedure EditMacro(Ch: Char);
  var
    StopKey: Integer; { Original local slot. }
  begin
    clearparams;
    setparam(1, 'CTRL-' + Ch);
    setparam(2, 'CTRL_' + Ch);
    StopKey := Ord(Ch) - 64;
    inmacro(Macros.SMacro[Pos(Ch, 'DEFR')], 240, Chr(Ord(Ch) - 64), Changed);
  end;

begin
  Changed := False;
  Done := False;
  ShowMacros;
  macok := False;
  repeat
    lpromptn($6DD);
    onek(Key, LangStr($6E0) + 'DEFR?');
    if Key = '?' then
    begin
      lprintn($6DE);
      lprintn($6DF);
    end
    else if (Key = 'D') or (Key = 'E') or (Key = 'F') or (Key = 'R') then EditMacro(Key)
    else if LangChar($6E0, 1) = Key then ShowMacros
    else if LangChar($6E0, 2) = Key then Done := True;
  until Done or HangUp;
  if Changed then
  begin
    OpenFile(MacroFile, $41, SizeOf(MacroRec));
    {$I+}
    if ThisUser.MacroPtr = -1 then ThisUser.MacroPtr := FileSize(MacroFile);
    Macros.UserID := ThisUser.UserID;
    Seek(MacroFile, ThisUser.MacroPtr);
    Write(MacroFile, Macros);
    Close(MacroFile);
    {$I-}
  end;
  macok := True;
end;

procedure sysopstatus;
begin
  if sysop then lprintn($13B)
  else lprintn($13C);
end;

procedure groupchange(S: String);
var
  GroupCode: Char;
  Reserved: array[1..3] of Byte;
  Done: Boolean;

  procedure DisplayGroups;
  var
    Count: Integer;
    GroupCode: Char;
    Reserved: Byte;
    Headed: Boolean;

    procedure PrintHeading(Wide: Boolean);
    begin
      if not Wide then
      begin
        lprintn($6E4);
        lprintn($6E5);
      end
      else
      begin
        lprint(LangStr($6E4) + ' ' + LangStr($6E4));
        lprint(LangStr($6E5) + ' ' + LangStr($6E5));
      end;
      Headed := True;
    end;

  begin
    nl;
    abort := False;
    Headed := False;
    Count := 0;
    GroupCode := '@';
    clearparams;
    for GroupCode := '@' to 'Z' do
      if not abort then
        if Common.Groups[GroupCode].Name <> '' then
          if Common.Groups[GroupCode].Visible or aacs(Common.Groups[GroupCode].ACS) then
          begin
            if not Headed then
              if ThisUser.LineLen < 80 then PrintHeading(False)
              else PrintHeading(True);
            setparam(1, aonoff(aacs(Common.Groups[GroupCode].ACS), GroupCode, ' '));
            setparam(2, Common.Groups[GroupCode].Name);
            lpromptn($6E6);
            if ThisUser.LineLen < 80 then nl
            else if Odd(Count) then nl
            else sprompt(' ');
            wkey;
            Inc(Count);
          end;
    if Odd(Count) then nl;
    if Count = 0 then lprintn($6E7);
  end;

  procedure SelectGroup(GroupCode: Char);
  var
    I: Integer;
    GotArea: Boolean;
  begin
    curconf := GroupCode;
    ThisUser.LastConf := GroupCode;
    sl1('Changed to group ' + GroupCode + '-' + Common.Groups[GroupCode].Name + '`07');
    if Config.CompressBases then newcomptables;
    if not mbaseac(board) then
    begin
      I := 0;
      GotArea := False;
      while (I < numboards) and (not GotArea) do
      begin
        loadboard(I);
        GotArea := mbaseac(I);
        if not GotArea then Inc(I);
      end;
      if I = numboards then loadboard(0);
      ThisUser.LastMsg := 0;
    end;
    if not fbaseac(board) then
    begin
      I := 0;
      GotArea := False;
      while (I < maxulb) and (not GotArea) do
      begin
        loadfileboard(I);
        GotArea := fbaseac(I);
        if not GotArea then Inc(I);
      end;
      if I = maxulb then loadfileboard(1);
      ThisUser.LastFile := 1;
    end;
    printf('GROUP' + GroupCode);
  end;

begin
  if (S <> '') and (S <> '!') then
  begin
    GroupCode := UpCase(S[1]);
    if GroupCode = '?' then DisplayGroups
    else case GroupCode of
      '@'..'Z':
        if Common.Groups[GroupCode].Name = '' then lprintn($6EA)
        else SelectGroup(GroupCode);
      else lprintn($6EB);
    end;
  end
  else
  begin
    if (novice in ThisUser.Flags) or (S = '!') then DisplayGroups;
    nl;
    Done := False;
    while (not Done) and (not HangUp) do
    begin
      lprintn($6E8);
      lpromptn($6E9);
      onek(GroupCode, '@ABCDEFGHIJKLMNOPQRSTUVWXYZ?'#13);
      case GroupCode of
        #13: Done := True;
        '?':
          begin
            DisplayGroups;
            nl;
          end;
        '@'..'Z':
          if Common.Groups[GroupCode].Name <> '' then
            if aacs(Common.Groups[GroupCode].ACS) then
            begin
              SelectGroup(GroupCode);
              Done := True;
            end;
      end;
    end;
  end;
end;

procedure setflags(FlagSet: Byte; S: String);
var
  Index, Len: Integer;
  Op, Flag: Char;
  Bad: Boolean;
  Access: ACrQs;

  procedure ShowError(Message: String);
  begin
    lprint(LangStr($189) + aonoff(FlagSet = 1, 'OF', 'OG') + Message);
    Bad := True;
  end;

begin
  Bad := False;
  S := allcaps(sqoutsp(S));
  Len := Length(S);
  Index := 1;
  while (Index <= Len) and (not Bad) do
  begin
    Op := S[Index];
    Inc(Index);
    if not (Op in ['!', '+', '-']) then ShowError(LangStr($18B) + ' "' + Op + '"')
    else if Index > Len then ShowError(LangStr($18C))
    else
    begin
      Flag := S[Index];
      Inc(Index);
      if not (Flag in ['A'..'Z']) then ShowError(LangStr($18D) + '"' + Flag + '"');
    end;
    if not Bad then
    begin
      if FlagSet = 1 then Access := ThisUser.AFlags1
      else Access := ThisUser.AFlags2;
      case Op of
        '+': Access := Access + [Flag];
        '-': Access := Access - [Flag];
        '!': if Flag in Access then Access := Access - [Flag]
             else Access := Access + [Flag];
      end;
      if FlagSet = 1 then ThisUser.AFlags1 := Access
      else ThisUser.AFlags2 := Access;
    end;
  end;
  topscr;
  if Config.CompressBases then newcomptables;
end;

end.
