{ Password checks, access tables and session utilities. }
unit COMMON1;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

const
  WaitColor: Byte = 0;

procedure Chat;
procedure ChatFile(Enable: Boolean);
function checkpw: Boolean;
function localinkey: Char;
procedure ReadPromptKey(Prompt: String; var Key: Char);
procedure exiterrorlevel;
procedure inittrapfile;
procedure local_input(var S: String; MaxLen: Integer);
procedure waitkey;
procedure moreprompt;
procedure sysopshell(AllowRemote: Boolean);
procedure wait(Show: Boolean);
procedure ReadChatLine(var S: String);
procedure newcomptables;
function cmbase(ToCompact: Byte; Area: Integer): Integer;
function cfbase(ToCompact: Byte; Area: Integer): Integer;

implementation

uses
  COMMON2, Common3, Crt, Fossil, Dos, Doors;

{ Check the supplied password. }
function checkpw: Boolean;
var
  Password: String[20];  { Password for checkpw }
  SavedSL, SavedDSL: Integer; { retained from the 2.5 password check }
begin
  checkpw := True;
  Password := '';
  inputmain(LangStr($138), Password, [#32..#254], Ord(LangChar($157, 1)), 20, 1, 0);
  if Password <> Config.SysopPW then
  begin
    checkpw := False;
    if (Password <> '') and RemoteSession then
      syslog('*** Entered wrong password ***' + '');
  end;
end;

{ Successor to Telegard 2.5 NewCompTables, using on-disk area maps. }
{ Access MAREAS.CMP and FAREAS.CMP. }
procedure newcomptables;
var
  SavedMsgArea, SavedFileArea: Integer;  { Saved message area and saved file area for newcomptables }
  Entry: AreaMapEntry;  { Data written to MessageAreaMap }
  Area, Compact: Integer;  { Area and compact for newcomptables }
begin
  Assign(MessageAreaMap, ConfigDir + '\MAREAS.CMP');
  {$I+}
  Rewrite(MessageAreaMap);
  for Area := 0 to Integer(numboards) do
  begin
    Entry[0] := Area;
    Entry[1] := Area;
    Write(MessageAreaMap, Entry);
  end;
  Assign(FileAreaMap, ConfigDir + '\FAREAS.CMP');
  Rewrite(FileAreaMap);
  for Area := 0 to maxulb do
  begin
    Entry[0] := Area;
    Entry[1] := Area;
    Write(FileAreaMap, Entry);
  end;
  if Config.CompressBases then
  begin
    SavedMsgArea := Integer(board);
    Compact := 1;
    for Area := 1 to Integer(numboards) do
    begin
      loadboard(Area);
      if mbaseac(Area) then
      begin
        Seek(MessageAreaMap, Area);
        Read(MessageAreaMap, Entry);
        Entry[1] := Compact;
        Seek(MessageAreaMap, Area);
        Write(MessageAreaMap, Entry);
        Seek(MessageAreaMap, Compact);
        Read(MessageAreaMap, Entry);
        Entry[0] := Area;
        Seek(MessageAreaMap, Compact);
        Write(MessageAreaMap, Entry);
        Inc(Compact);
      end;
    end;
    SavedFileArea := CurrentFileAreaNum;
    Compact := 0;
    for Area := 0 to maxulb do
    begin
      loadfileboard(Area);
      if fbaseac(Area) then
      begin
        Seek(FileAreaMap, Area);
        Read(FileAreaMap, Entry);
        Entry[1] := Compact;
        Seek(FileAreaMap, Area);
        Write(FileAreaMap, Entry);
        Seek(FileAreaMap, Compact);
        Read(FileAreaMap, Entry);
        Entry[0] := Area;
        Seek(FileAreaMap, Compact);
        Write(FileAreaMap, Entry);
        Inc(Compact);
      end;
    end;
    loadboard(SavedMsgArea);
    loadfileboard(SavedFileArea);
  end;
  Close(FileAreaMap);
  Close(MessageAreaMap);
  {$I-}
end;

{ Access MAREAS.CMP. }
function cmbase(ToCompact: Byte; Area: Integer): Integer;
var
  Entry: AreaMapEntry;  { Data read from MessageAreaMap }
begin
  if not Config.CompressBases then cmbase := Area
  else
  begin
    Assign(MessageAreaMap, ConfigDir + '\MAREAS.CMP');
    OpenFile(MessageAreaMap, $40, SizeOf(AreaMapEntry));
    if IOResult = 2 then
    begin
      newcomptables;
      OpenFile(MessageAreaMap, $40, SizeOf(AreaMapEntry));
    end;
    {$I+}
    if (Area >= 0) and (Area < FileSize(MessageAreaMap)) then
    begin
      Seek(MessageAreaMap, Area);
      Read(MessageAreaMap, Entry);
      cmbase := Entry[ToCompact];
    end
    else cmbase := -1;
    Close(MessageAreaMap);
    {$I-}
  end;
end;

{ Access FAREAS.CMP. }
function cfbase(ToCompact: Byte; Area: Integer): Integer;
var
  Entry: AreaMapEntry;  { Data read from FileAreaMap }
begin
  if not Config.CompressBases then cfbase := Area
  else
  begin
    Assign(FileAreaMap, ConfigDir + '\FAREAS.CMP');
    OpenFile(FileAreaMap, $40, SizeOf(AreaMapEntry));
    if IOResult = 2 then
    begin
      newcomptables;
      OpenFile(FileAreaMap, $40, SizeOf(AreaMapEntry));
    end;
    {$I+}
    if (Area >= 0) and (Area < FileSize(FileAreaMap)) then
    begin
      Seek(FileAreaMap, Area);
      Read(FileAreaMap, Entry);
      cfbase := Entry[ToCompact];
    end
    else cfbase := -1;
    Close(FileAreaMap);
    {$I-}
  end;
end;

{ Read prompt key and update Color. }
procedure ReadPromptKey(Prompt: String; var Key: Char);
var
  Index, Width: Integer;  { Index and width for ReadPromptKey }
  CursorCount: String[3];  { Cursor count from cstrl }
  Color: Byte;  { Color for ReadPromptKey }
begin
  NoSound;
  Color := curco;
  Width := lenn(mci(Prompt));
  lil := 0;
  lprompt(Prompt);
  COMMON.getkey(Key);
  if okansi or okavatar then
  begin
    CursorCount := cstrl(Width);
    if outcom and not HangUp then
    begin
      if okansi then
      begin
        pr1(#27'[' + CursorCount + 'D');
        for Index := 1 to Width do pr1(' ');
        pr1(#27'[' + CursorCount + 'D');
      end
      else if okavatar then
        pr1(#25#8 + Chr(Width) + #25 + ' ' + Chr(Width) + #25#8 + Chr(Width));
    end;
    {$I+}
    if wantout then
    begin
      for Index := 1 to Width do Write(#8);
      for Index := 1 to Width do Write(' ');
      for Index := 1 to Width do Write(#8);
    end;
  end
  else
  begin
    for Index := 1 to Width do outchar(#8);
    for Index := 1 to Width do outchar(' ');
    for Index := 1 to Width do outchar(#8);
    if trapping then
    begin
      for Index := 1 to Width do Write(trapfile, #8);
      for Index := 1 to Width do Write(trapfile, ' ');
      for Index := 1 to Width do Write(trapfile, #8);
    end;
    {$I-}
  end;
  if not HangUp then setc(Color);
end;

{ Wait for keyboard input. }
procedure waitkey;
var
  Key: Char;  { Key for waitkey }
begin
  ReadPromptKey(LangStr($140), Key);
end;

{ Update Key and abort during moreprompt. }
procedure moreprompt;
var
  Done: Boolean;  { Signals completion of the loop }
  Key: Char;  { Key for moreprompt }
begin
  repeat
    Done := True;
    ReadPromptKey(LangStr($127), Key);
    Key := UpCase(Key);
    if (LangChar($128, 2) = Key) or (Key = #14) then
      abort := True
    else if LangChar($128, 3) = Key then
      pausemode := 0
    else if (LangChar($128, 1) <> Key) and (Key <> ' ') and (Key <> #13) then
      Done := False;
  until Done or HangUp;
end;

{ Update WaitColor and Width during wait. }
procedure wait(Show: Boolean);
var
  Index, Width: Integer;  { Index and width for wait }
begin
  if Show then
  begin
    WaitColor := curco;
    lpromptn($13F);
  end
  else
  begin
    Width := lenn(mci(LangStr($13F)));
    for Index := 1 to Width do sprompt(#8);
    for Index := 1 to Width do sprompt(' ');
    for Index := 1 to Width do sprompt(#8);
    setc(WaitColor);
  end;
end;

{ Initialize trapfile using TRAP.MSG. }
procedure inittrapfile;
begin
  if Config.GlobalTrap or (trapactivity in ThisUser.Status) then trapping := True
  else trapping := False;
  if trapping then
  begin
    if trapseparate in ThisUser.Status then
      Assign(trapfile, Config.LogsPath + 'TRAP' + cstrl(CurrentUserNum) + '.MSG')
    else
      Assign(trapfile, Config.LogsPath + 'TRAP.MSG');
    Append(trapfile);
    if IOResult <> 0 then
    begin
      {$I+}
      Rewrite(trapfile);
      WriteLn(trapfile);
      {$I-}
    end;
  end;
end;

{ Update FileName and CapturingChat during ChatFile. }
procedure ChatFile(Enable: Boolean);
var
  FileName: String[91];  { File name for ChatFile }
  CR: Boolean;
begin
  FileName := 'chat';
  if ChatSeparate in ThisUser.Status then FileName := FileName + cstrl(CurrentUserNum);
  FileName := Config.LogsPath + FileName + '.msg';
  {$I+}
  if not Enable then
  begin
    if CapturingChat then
    begin
      commandline(' Chat Capture OFF (Recorded in "' + FileName + '")');
      WriteLn(ChatCapture, '');
      CapturingChat := False;
      if TextRec(ChatCapture).Mode <> fmClosed then Close(ChatCapture);
    end;
  end
  else
  begin
    CapturingChat := True;
    if TextRec(ChatCapture).Mode = fmOutput then Close(ChatCapture);
    Assign(ChatCapture, FileName);
    CR := False;
    OpenFile(ChatCapture, -1, 0);
    if IOResult <> 0 then Rewrite(ChatCapture)
    else
    begin
      Close(ChatCapture);
      Append(ChatCapture);
    end;
    commandline(' Chat Capture ON ("' + FileName + '")');
    WriteLn(ChatCapture, replicate('-', 78));
    WriteLn(ChatCapture, ' * Chat captured via Telegard ' + BBSVersionText + RegistrationName);
    WriteLn(ChatCapture, '        Date/Time: ' + etime(ltime));
    WriteLn(ChatCapture, '             User: ' + ThisUser.RealName + ' (' + ThisUser.Name + ')');
    WriteLn(ChatCapture, '       Connection: Node ', NodeNumber, ', ', spd, ' bps');
    WriteLn(ChatCapture, '');
  end;
  {$I-}
end;

{ Update Position and Key during local_input. }
procedure local_input(var S: String; MaxLen: Integer);
var
  Position: Integer;  { Index into S }
  Key: Char;  { Key for local_input }
begin
  Position := 1;
  {$I+}
  repeat
    Key := GetKey;
    if Key in [#32..#255] then
    begin
      if Position <= MaxLen then
      begin
        S[Position] := Key;
        Inc(Position);
        Write(Key);
      end;
    end
    else
      case Key of
        #8:
          if Position > 1 then
          begin
            Key := #8;
            Write(#8' '#8);
            Dec(Position);
          end;
        #21, #24:
          while Position <> 1 do
          begin
            Dec(Position);
            Write(#8' '#8);
          end;
      end;
  until (Key = #13) or (Key = #14);
  S[0] := Chr(Position - 1);
  if WhereY <= Hi(WindMax) - Hi(WindMin) then WriteLn;
  {$I-}
end;

{ Update Key and buf during localinkey. }
function localinkey: Char;
var
  Key: Char;  { Key for localinkey }
begin
  Key := #0;
  localinkey := #0;
  if KeyPressed then
  begin
    Key := ReadKey;
    if TextAttr <> Config.SysOpColor then setc(Config.SysOpColor);
    if Key = #0 then
      if KeyPressed then
      begin
        Key := ReadKey;
        SysOpKeys(Key);
        if Key = '.' then Key := #1 else Key := #0;
        if buf <> '' then
        begin
          Key := buf[1];
          buf := Copy(buf, 2, Length(buf) - 1);
        end;
      end;
    localinkey := Key;
  end
  else if RemoteSession and not Com_Rx_Empty then
  begin
    Key := cinkey;
    if TextAttr <> Config.UserColor then setc(Config.UserColor);
    localinkey := Key;
  end
  else GiveTimeSlice;
end;

{ Read chat line and update Position. }
procedure ReadChatLine(var S: String);
var
  Width, Index, Position, G, I, J: Integer;  { Width through j for ReadChatLine }
  Key: Char;  { Data written to trapfile }
begin
  Position := 1;
  S := '';
  if ChatCarry <> '' then
  begin
    sprompt(ChatCarry);
    S := ChatCarry;
    ChatCarry := '';
    Position := Length(S) + 1;
  end;
  {$I+}
  repeat
    COMMON.getkey(Key);
    checkhangup;
    case Key of
      #32..#255:
        if Position < 79 then
        begin
          S[Position] := Key;
          pap := Position;
          Inc(Position);
          outchar(Key);
          if trapping then Write(trapfile, Key);
        end;
      #27:
        if Position < 79 then
        begin
          S[Position] := Key;
          Inc(Position);
          outchar(Key);
          if trapping then Write(trapfile, Key);
        end;
      #8:
        if Position > 1 then
        begin
          Dec(Position);
          pap := Position;
          sprompt(#8' '#8);
        end;
      #24:
        begin
          for Width := 1 to Position - 1 do sprompt(#8' '#8);
          Position := 1;
          pap := 0;
        end;
      #7:
        if outcom then sendcom1(#7);
      #23:
        if Position > 1 then
          repeat
            Dec(Position);
            pap := Position;
            sprompt(#8' '#8);
          until (Position = 1) or (S[Position] = ' ');
      #9:
        begin
          Width := 5 - (Position mod 5);
          if Position + Width < 79 then
            for Index := 1 to Width do
            begin
              S[Position] := ' ';
              Inc(Position);
              pap := Position;
              sprompt(' ');
            end;
        end;
    end;
  until (Key = #13) or (Position = 79) or HangUp or not inchat;
  {$I-}
  if not inchat then
  begin
    Key := #13;
    inchat := False;
  end;
  S[0] := Chr(Position - 1);
  if Key <> #13 then
  begin
    Width := Position - 1;
    while (Width > 0) and (S[Width] <> ' ') and (S[Width] <> #8) do Dec(Width);
    if (Width > Position div 2) and (Width <> Position - 1) then
    begin
      ChatCarry := Copy(S, Width + 1, Position - Width);
      for Index := Position - 2 downto Width do sprompt(#8);
      for Index := Position - 2 downto Width do sprompt(' ');
      S[0] := Chr(Width - 1);
    end;
  end;
  nl;
end;

{ Update Started and ThisUser.Status during Chat. }
procedure Chat;
var
  SavedTime, Started, Duration: LongInt;  { Saved time, started and duration for Chat }
  LogText, Line: String;  { Log text and line for Chat }
  DoorResult, Tone, SavedColumn: Integer;  { Door result, tone and saved column for Chat }
  SavedPrinting, SavedInput, SavedEcho: Boolean;  { Saved printing, saved input and saved echo flag for Chat }
begin
  NoSound;
  Started := ltime;
  ThisUser.Status := ThisUser.Status - [Alert];
  SavedEcho := ChatEcho;
  SavedColumn := pap;
  inchat := True;
  ChatRequested := False;
  DoorResult := -1;
  if not HangUp and (Config.ExternalChat <> '') then
  begin
    LogText := expandcmd(Config.ExternalChat);
    case Config.ChatDoorType of
      1: write_door_sys(False);
      2: write_dorinfo1_def(False);
      3: write_chain_txt(False);
      4: write_pcboard_sys(False);
    end;
    shelldos(False, Config.SwapOnFSE, LogText, '', 'Executing external chat door . . .', DoorResult);
    ChatReasonText := '';
  end;
  if DoorResult = -1 then
  begin
    SavedEcho := ChatEcho;
    SavedColumn := pap;
    inchat := True;
    ChatRequested := False;
    if Config.AutoChatOpen then ChatFile(True)
    else if ChatAuto in ThisUser.Status then ChatFile(True);
    lprintn($13D);
    setc(Config.SysOpColor);
    if ChatReasonText <> '' then
    begin
      commandline(' Chat: ' + ChatReasonText);
      sprint(' ');
      ChatReasonText := '';
    end;
    {$I+}
    repeat
      ReadChatLine(Line);
      if Line[1] = '/' then Line := allcaps(Line);
      if Line = '/?' then
      begin
        lprintn($132);
        lprintn($133);
      end
      else if Line = LangStr($136) then cls
      else if Line = LangStr($137) then
      begin
        if audiohours then
        begin
          for Tone := 650 to 700 do
          begin
            Sound(Tone);
            Delay(4);
            NoSound;
          end;
          Tone := 700;
          repeat
            Dec(Tone);
            Sound(Tone);
            Delay(2);
            NoSound;
          until Tone = 200;
        end;
        sprompt(#7#7);
      end
      else if Line = LangStr($134) then
      begin
        lprintn($139);
        HangUp := True;
      end
      else if Line = LangStr($135) then
      begin
        inchat := False;
        lprintn($13A);
      end;
      if CapturingChat then WriteLn(ChatCapture, Line);
    until not inchat or HangUp;
    lprintn($13E);
  end;
  Duration := ltime - Started;
  if Config.ChatTime then FreeTime := FreeTime + Duration;
  tleft;
  LogText := 'Chatted for ' + ctime(Duration);
  if CapturingChat then
  begin
    LogText := LogText + '  -{ Recorded in CHAT';
    if ChatSeparate in ThisUser.Status then LogText := LogText + cstrl(CurrentUserNum);
    LogText := LogText + '.MSG }-';
  end;
  syslog(LogText);
  inchat := False;
  if HangUp and CapturingChat then
  begin
    WriteLn(ChatCapture);
    WriteLn(ChatCapture, 'NO CARRIER');
    WriteLn(ChatCapture);
    WriteLn(ChatCapture, '>> Carrier lost . . .');
    WriteLn(ChatCapture);
  end;
  {$I-}
  pap := SavedColumn;
  ChatEcho := SavedEcho;
  commandline('');
  if CapturingChat then ChatFile(False);
end;

{ Update SavedColor and Started during sysopshell. }
procedure sysopshell(AllowRemote: Boolean);
var
  Screen: array[0..8000] of Byte;  { Screen table for sysopshell }
  SavedX, SavedY: Integer;  { Saved x and saved y for sysopshell }
  Command, Directory: String;  { Command and directory for sysopshell }
  Started: LongInt;  { Started for sysopshell }
  SavedMode, SavedPort, ErrorLevel: Integer;  { Saved mode, saved port and error level for sysopshell }
  SavedColor: Byte;  { Saved color for sysopshell }
begin
  SavedColor := curco;
  GetDir(0, Directory);
  Started := ltime;
  if useron and RemoteSession then
  begin
    lpromptn($190);
    Delay(800);
  end;
  Command := '';
  shelldos(False, Config.SwapOnDOSShell, '', '',
    'Type "EXIT" to return to the BBS . . . ', ErrorLevel);
  LastShellReturn := ltime;
  if useron then Com_Flush_Rx;
  {$I+}
  ChDir(Directory);
  {$I-}
  if useron then
  begin
    FreeTime := ltime + FreeTime - Started;
    topscr;
    if RemoteSession then lprintn($191);
  end;
  TextAttr := SavedColor;
  setc(SavedColor);
end;

{ Update Key and Code during exiterrorlevel. }
procedure exiterrorlevel;
var
  Screen: array[0..8000] of Byte;  { Screen table for exiterrorlevel }
  SavedX, SavedY: Integer;  { Saved x and saved y for exiterrorlevel }
  Answer: String;  { Answer for exiterrorlevel }
  UsedTime: LongInt;  { Used time for exiterrorlevel }
  SavedCode, Code: Integer;  { Saved code and code for exiterrorlevel }
  Key: Char;  { Key for exiterrorlevel }
  RaiseError: Boolean;  { Raise error flag for exiterrorlevel }
begin
  commandline(' Exit at Errorlevel ' + cstrl(exiterrors) + '? (A)bort, (O)ther or (Y)es : ');
  repeat Key := UpCase(GetKey) until Key in [#13, 'A', 'O', 'Y'];
  Code := -1;
  case Key of
    'O':
      begin
        commandinput(' Exit at errorlevel (-1 to abort) : ', Answer);
        if Answer <> '' then Code := value(Answer);
      end;
    'Y': Code := exiterrors;
  end;
  if Code <> -1 then
  begin
    commandline(' Generate a run-time error? [Yes] : ');
    repeat Key := UpCase(GetKey) until Key in [#13, 'N', 'Y'];
    RaiseError := Key <> 'N';
  end;
  if Code <> -1 then
  begin
    exiterrors := Byte(Code);
    if RaiseError then RunError(Code)
    else Halt(Code);
  end
  else commandline('');
end;

end.
