{ Waiting for calls screen. }
unit WFCMenu;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure wfcmenus;
procedure initvars;
procedure initsession;
procedure loadsysop;
function localpw: Boolean;
function resetmodem: Boolean;

{ Entry points retained for code comparison. }
procedure DrawScreenText(X, Y, FirstColor, SecondColor: Byte; First, Second: astr);
procedure DrawBorder(Left, Top, Right, Bottom, BorderColor, TitleColor, FillColor: Byte; Title: astr);
procedure DrawWaitingLayout(Force: Boolean);
procedure RefreshWaitingClock;
procedure RefreshWaitingScreen;
procedure DrawModemReplies;
procedure DrawWaitingStatus;
procedure LogWaitingStatus(Status: String);
procedure DisplayModemReply(Reply: String);
procedure DrawWaitingPrompt(var Prompt, Reply; PromptLength, InputLength: Word;
  DrawInput, ReservedMode: Boolean; Timeout: Byte);
function ModemClock: LongInt;
function ModemElapsed(Started, Current: LongInt): LongInt;
procedure ModemDelay(Tenths: Byte);
function ModemReplyMatches(Reply, Expected: String): Boolean;
procedure SendModemCommand(Command: String);
function ReadModemReply: String;
function InitializeWaitingModem: Boolean;
procedure TakePhoneOffHook;
function AnswerPhone(var Baud: LongInt; var Reliable: Boolean): Boolean;
procedure SaveWaitingUser;
procedure CheckWaitingEvents;
procedure MessageQuickAccess;
procedure FileQuickAccess;
procedure PrepareModem;
procedure SetPhoneOffHook;
function ReceiveWaitingCall: Boolean;

const
  NewAccountPrompt: array[1..22] of Char = 'New WFC Account Name: ';
  LoginPrompt: array[1..38] of Char = 'Local login (y/N), (s)ysop or (f)ast? ';
  CommandPopup: array[1..252] of Char =
    '(C)aller Listing    (A)nswer|(F)ile Section      (H)angup|(L)SysOp Logs ' +
    '      (+)Initialize|(M)essage Section   (O)ffhook toggle|(S)ystem Config' +
    '|(T)System Manager   SPACE User Login|(W)ho''s Online      ALT-J OS Shell' +
    '|(Z)History Logs     (Q)uit to DOS  ';
  NeedFossilIdent: Boolean = True;
  wfcuser: Word = 0;
  WaitingCaption: String[7] = 'Local  ';
  WaitingNotice: array[1..46] of Char = '        Network Mode Started||SysOp Password? ';

var
  RingCount: Byte;  { Ring count in WFCMENU }
  ReceivedRing, SysOpAvailable, WasOffHook,  { Received ring, sys op available and was off hook for WFCMENU }
  ScreenBlanked, RedrawWaiting, LocalLogin, PhoneOffHook: Boolean;  { Screen blanked, redraw waiting, local login and phone off hook flag }
  WaitingHistory: array[1..12] of String[29];  { Waiting history table }
  ModemReplyHistory: array[1..4] of String[16];  { Modem reply history table }
  OffHookReply: String[80];  { Off hook reply in WFCMENU }
  LastConnection, IncomingBaud, LastDisplayedMinute,  { Last connection, incoming baud and last displayed minute for WFCMENU }
  LastConnectPrompt, IdleTimer, LastRing, LastModemInit: LongInt;  { Last connect prompt, idle timer, last ring and last modem init }
  WaitingCommand, LoginKey: Char;  { Waiting command and login key }
  WaitingReserve: array[1..6] of Byte;  { Waiting reserve table }

implementation

uses
  COMMON3, Common1, Crt, Dos, Doors, Email, Events, FileEdit,
  FileQue, FileTest, Fossil, Groups, Language, MailRead, Misc1, MiscX,
  NodeList, QWK, ShortMsg, SysOp2, SysOp11, SysOp21;

var
  WaitingBaudText: String[6] absolute spd;  { Waiting baud text in WFCMENU }

{ Draw screen text and update SavedColor. }
procedure DrawScreenText(X, Y, FirstColor, SecondColor: Byte; First, Second: astr);
var
  SavedColor: Byte;  { Saved color for DrawScreenText }
begin
  if not ScreenBlanked then
  begin
    SavedColor := TextAttr;
    GotoXY(X, Y);
    lcolor(FirstColor);
    Write(First);
    lcolor(SecondColor);
    Write(Second);
    lcolor(SavedColor);
  end;
end;

{ Draw border and update SavedColor. }
procedure DrawBorder(Left, Top, Right, Bottom, BorderColor, TitleColor, FillColor: Byte; Title: astr);
var
  SavedColor, X, Y: Byte;  { Saved color, x and y for DrawBorder }
  Edge: Char;  { Edge for DrawBorder }
begin
  SavedColor := TextAttr;
  lcolor(FillColor);
  SetWindow(Left, Top, Right, Bottom);
  ClrScr;
  SetWindow(1, 1, 80, ScreenRows);
  lcolor(BorderColor);
  for Y := Top to Bottom do
    for X := Left to Right do
      if (X = Left) or (X = Right) or (Y = Top) or (Y = Bottom) then
      begin
        GotoXY(X, Y);
        if X = Left then
        begin
          if Y = Top then Edge := #218
          else if Y = Bottom then Edge := #192
          else Edge := #179;
        end
        else if X = Right then
        begin
          if Y = Top then Edge := #191
          else if Y = Bottom then Edge := #217
          else Edge := #179;
        end
        else Edge := #196;
        Write(Edge);
      end;
  if Title <> '' then
  begin
    lcolor(TitleColor);
    if Length(Title) <= 2 then GotoXY(Left + 1, Top)
    else GotoXY(Left + 2, Top);
    Write(' ' + Title + ' ');
  end;
  lcolor(SavedColor);
end;

{ Refresh waiting screen and update EventIndex. }
procedure RefreshWaitingScreen;
var
  EventIndex: Integer;  { Event index from checkevents }

  { Format available. }
  function FormatAvailable(Value: String): String;
  begin
    if EventIndex > -1 then FormatAvailable := Value
    else FormatAvailable := '*';
  end;

begin
  if ReadSystemSettings then WriteSystemSettings;
  DrawScreenText(61, 7, Config.WFC[6], Config.WFC[7], 'System     ', OperatingEnvironment);
  DrawScreenText(61, 8, Config.WFC[6], Config.WFC[7], ' Version   ', DosVersionText);
  DrawScreenText(61, 9, Config.WFC[6], Config.WFC[7], 'Memory (K) ', cstrl(FreeDosMemK));
  DrawScreenText(61, 10, Config.WFC[6], Config.WFC[7], ' Reserved  ', cstrl(MemAvailK));
  DrawScreenText(61, 11, Config.WFC[6], Config.WFC[7], ' Used      ', cstrl(Word(DosMemK - MaxAvailK)));
  DrawScreenText(61, 12, Config.WFC[6], Config.WFC[7], ' Stack     ', cstrl(StackK));
  DrawScreenText(61, 13, Config.WFC[6], Config.WFC[7], 'Disk (K)   ', cstrl(freek(0)));
  DrawScreenText(61, 14, Config.WFC[6], Config.WFC[7], '~SHARE     ', stripcolor(syn(ShareInstalled)));
  DrawScreenText(61, 16, Config.WFC[6], Config.WFC[7], 'Status     ', WaitingCaption);
  DrawScreenText(61, 17, Config.WFC[6], Config.WFC[7], 'SysOp      ', stripcolor(syn(sysop)) + '  ');
  DrawScreenText(61, 18, Config.WFC[6], Config.WFC[7], '# Callers  ', cstrl(SystemSettings.callernum));

  EventIndex := checkevents('A');
  DrawScreenText(28, 21, Config.WFC[6], Config.WFC[7], 'Access      ',
    FormatAvailable(mln(EventList^[EventIndex].Desc, 31) +
      mrn(' ' + eventleft(EventIndex) + '', 8)));
  EventIndex := checkevents('C');
  DrawScreenText(28, 22, Config.WFC[6], Config.WFC[7], 'Chat/SysOp  ',
    FormatAvailable(mln(EventList^[EventIndex].Desc, 31) +
      mrn(' ' + eventleft(EventIndex) + '', 8)));
  EventIndex := nextevent(False);
  DrawScreenText(28, 23, Config.WFC[6], Config.WFC[7], 'OS/External ',
    FormatAvailable(mln(EventList^[EventIndex].Desc, 23) + ' ' +
      mln(EventList^[EventIndex].EType + '-' + eventstart(EventIndex), 7) +
      mrn(' @' + eventwhen(EventIndex) + '', 8)));
  DrawScreenText(57, 25, Config.WFC[10], 0, etime(ltime), '');
end;

{ Draw modem replies using DrawScreenText. }
procedure DrawModemReplies;
var
  Index: Integer;  { Index into ModemReplyHistory }
begin
  for Index := 1 to 4 do
    DrawScreenText(3, Index + 6, Config.WFC[8], 0, ModemReplyHistory[Index], '');
end;

{ Draw waiting status and update StatusLineIndex. }
procedure DrawWaitingStatus;
begin
  for StatusLineIndex := 1 to 12 do
    DrawScreenText(28, StatusLineIndex + 6, Config.WFC[8], 0, WaitingHistory[StatusLineIndex], '');
end;

{ Draw waiting layout and update ScreenBlanked. }
procedure DrawWaitingLayout(Force: Boolean);
var
  Index, ActivityStart: Integer;  { Index and activity start for DrawWaitingLayout }
begin
  if ScreenBlanked or Force then
  begin
    TextAttr := 7;
    SetWindow(1, 1, 80, ScreenRows);
    SetCursor(False);
    cls;
    ScreenBlanked := False;
    DrawBorder(1, 1, 80, 5, Config.WFC[1], Config.WFC[2], Config.WFC[3], '');
    DrawScreenText(3, 2, Config.WFC[2], 0, centre(verline(1), 78), '');
    DrawScreenText(3, 3, Config.WFC[2], 0, centre(verline(2), 78), '');
    DrawScreenText(3, 4, Config.WFC[3], 0, centre(Config.BBSName +
      aonoff(NodeNumber <> 0, ' (Node ' + cstrl(NodeNumber) + ')', ''), 78), '');

    DrawBorder(1, 6, 20, 11, Config.WFC[4], Config.WFC[5], Config.WFC[6], 'Modem Status');
    if localioonly then DrawScreenText(3, 7, Config.WFC[8], 0, 'Local I/O Only', '')
    else DrawModemReplies;

    DrawBorder(1, 12, 20, 24, Config.WFC[4], Config.WFC[5], Config.WFC[6], 'Statistics');
    OpenFile(HistoryFile, 64, SizeOf(HistoryRec));
    Seek(HistoryFile, FileSize(HistoryFile) - 1);
    Read(HistoryFile, History);
    Close(HistoryFile);
    DrawScreenText(3, 13, Config.WFC[6], Config.WFC[7], 'Active   ', percent(History.Active, 1440));
    DrawScreenText(3, 14, Config.WFC[6], Config.WFC[7], 'Calls    ', cstrl(History.Calls));
    DrawScreenText(3, 15, Config.WFC[6], Config.WFC[7], 'Public   ', cstrl(History.PubPost));
    DrawScreenText(3, 16, Config.WFC[6], Config.WFC[7], 'Private  ', cstrl(History.PrivPost));
    DrawScreenText(3, 17, Config.WFC[6], Config.WFC[7], 'Netmail  ', cstrl(History.NetPost));
    DrawScreenText(3, 18, Config.WFC[6], Config.WFC[7], 'Uploads  ', cstrl(History.Uploads));
    DrawScreenText(3, 19, Config.WFC[6], Config.WFC[7], 'UL (KB)  ', cstrl(History.UK));
    DrawScreenText(3, 20, Config.WFC[6], Config.WFC[7], 'Dnloads  ', cstrl(History.Downloads));
    DrawScreenText(3, 21, Config.WFC[6], Config.WFC[7], 'DL (KB)  ', cstrl(History.DK));
    DrawScreenText(3, 22, Config.WFC[6], Config.WFC[7], 'Errors   ', cstrl(History.CritErr));
    DrawScreenText(3, 23, Config.WFC[6], Config.WFC[7], 'Newusers ', cstrl(History.NewUsers));

    DrawBorder(21, 6, 25, 24, Config.WFC[4], Config.WFC[5], Config.WFC[6], '%');
    ActivityStart := 23 - Round(History.Active / 1440 * 18);
    for Index := 7 to 23 do
    begin
      if Byte(Index) in [10, 15, 19] then DrawScreenText(21, Index, Config.WFC[4], 0, 'Ãú ú´', '');
      if Index > ActivityStart then DrawScreenText(23, Index, Config.WFC[9], 0, 'Û', '')
      else DrawScreenText(23, Index, Config.WFC[9], 0, '±', '');
    end;
    DrawBorder(26, 6, 58, 19, Config.WFC[4], Config.WFC[5], Config.WFC[6], 'Activity');
    DrawWaitingStatus;
    DrawBorder(59, 6, 80, 19, Config.WFC[4], Config.WFC[5], Config.WFC[6], 'Resources');
    DrawBorder(26, 20, 80, 24, Config.WFC[4], Config.WFC[5], Config.WFC[6], 'Events');
    GotoXY(1, 25);
    lcolor(Config.WFC[10]);
    ClrEol;
    DrawScreenText(1, 25, Config.WFC[10], 0, ' Press ESC for Command Menu', '');
    RefreshWaitingScreen;
  end;
end;

{ Refresh waiting clock and update LastDisplayedMinute. }
procedure RefreshWaitingClock;
var
  Minute, Second, UnusedTime: Word;  { Minute, second and unused time for RefreshWaitingClock }
begin
  GetTime(UnusedTime, Minute, Second, UnusedTime);
  if Minute <> LastDisplayedMinute then
  begin
    LastDisplayedMinute := Minute;
    if Config.Heartbeat then
      if Second < 1 then
        if audiohours then
        begin
          Sound(175);
          Delay(15);
          NoSound;
          Delay(85);
          Sound(125);
          Delay(15);
          NoSound;
        end;
    if not ScreenBlanked then RefreshWaitingScreen;
  end;
end;

{ Log waiting status using DrawWaitingStatus. }
procedure LogWaitingStatus(Status: String);
var
  Reserved: Word;  { Reserved storage }
begin
  Status := Copy(ctime(ltime), 1, 5) + ' ' + Status;
  Status := mln(Status, 29);
  Move(WaitingHistory[2], WaitingHistory[1], 11 * SizeOf(WaitingHistory[1]));
  WaitingHistory[12] := Status;
  DrawWaitingStatus;
end;

{ Display modem reply using DrawModemReplies. }
procedure DisplayModemReply(Reply: String);
var
  Reserved: Word;  { Reserved storage }
begin
  if Reply = '' then Exit;
  Reply := mln(Reply, 16);
  Move(ModemReplyHistory[2], ModemReplyHistory[1], 3 * SizeOf(ModemReplyHistory[1]));
  ModemReplyHistory[4] := Reply;
  DrawModemReplies;
end;

type
  CharCursor = packed record
    case Boolean of
      False: (Address: ^Char);
      True: (Offset, Segment: Word);
  end;

{ Draw waiting prompt and update SavedColor. }
procedure DrawWaitingPrompt(var Prompt, Reply; PromptLength, InputLength: Word;
  DrawInput, ReservedMode: Boolean; Timeout: Byte);
var
  Left, Top, LineCount, LineWidth, MaxWidth, SavedColor, Index, CursorX, CursorY: Byte;  { Left through cursor y for DrawWaitingPrompt }
  PromptStart, ReplyStart, Cursor: CharCursor;  { Prompt start, reply start and cursor for DrawWaitingPrompt }
  Reserved: Word;  { Reserved storage }
  Screen: ScreenRec;  { Working ScreenRec record }
begin
  SaveScreen(Screen);
  SavedColor := TextAttr;
  MaxWidth := 0;
  LineWidth := 0;
  LineCount := 1;
  { Copy the incoming far pointers without dereferencing their parameters. }
  asm
    mov ax, word ptr Prompt
    mov dx, word ptr Prompt+2
    mov word ptr Cursor, ax
    mov word ptr Cursor+2, dx
    mov ax, word ptr Reply
    mov dx, word ptr Reply+2
    mov word ptr ReplyStart, ax
    mov word ptr ReplyStart+2, dx
    mov ax, word ptr Prompt
    mov dx, word ptr Prompt+2
    mov word ptr PromptStart, ax
    mov word ptr PromptStart+2, dx
  end;
  for Index := 1 to Byte(PromptLength) do
  begin
    if Cursor.Address^ = '|' then
    begin
      if LineWidth > MaxWidth then MaxWidth := LineWidth;
      LineWidth := 0;
      Inc(LineCount);
    end
    else Inc(LineWidth);
    Inc(Cursor.Offset);
  end;
  if DrawInput then Inc(LineWidth, Byte(InputLength));
  if LineWidth > MaxWidth then MaxWidth := LineWidth;
  Left := (80 - (MaxWidth + 3)) shr 1;
  Top := (25 - (LineCount + 1)) shr 1;
  DrawBorder(Left + 1, Top + 1, Left + MaxWidth + 4, Top + LineCount + 2, 8, 8, 8, '');
  DrawBorder(Left, Top, Left + MaxWidth + 3, Top + LineCount + 1,
    Config.WFC[1], Config.WFC[1], Config.WFC[2], '');
  Cursor := PromptStart;
  CursorX := Left + 2;
  CursorY := Top + 1;
  lcolor(Config.WFC[2]);
  for Index := 1 to Byte(PromptLength) do
  begin
    if Cursor.Address^ = '|' then
    begin
      Inc(CursorY);
      CursorX := Left + 2;
    end
    else
    begin
      GotoXY(CursorX, CursorY);
      Write(Cursor.Address^);
      Inc(CursorX);
    end;
    Inc(Cursor.Offset);
  end;
  lcolor(Config.WFC[3]);
  MaxWidth := CursorX;
  if DrawInput then
    for Index := 1 to Byte(InputLength) do
    begin
      GotoXY(CursorX + Index - 1, CursorY);
      Write(#176);
    end;
  GotoXY(MaxWidth, CursorY);
  Cursor := ReplyStart;
  LastConnection := ltime;

  if InputLength = 1 then
  begin
    while (buf = '') and not KeyPressed and (ltime - LastConnection < Timeout) do
      GiveTimeSlice;
    if ltime - LastConnection < Timeout then Cursor.Address^ := UpCase(inkey)
    else Cursor.Address^ := #0;
  end
  else
  begin
    Inc(Cursor.Offset);
    ReplyStart.Address^ := #0;
    while ltime - LastConnection < Timeout do
      if KeyPressed then
      begin
        Cursor.Address^ := UpCase(ReadKey);
        if Cursor.Address^ = #8 then
        begin
          if ReplyStart.Address^ > #0 then
          begin
            Dec(Cursor.Offset);
            ReplyStart.Address^ := Pred(ReplyStart.Address^);
            Dec(MaxWidth);
            GotoXY(MaxWidth, CursorY);
            Write('x');
            GotoXY(MaxWidth, CursorY);
          end;
        end
        else if Cursor.Address^ = #13 then Break
        else
        begin
          GotoXY(MaxWidth, CursorY);
          Write(#254);
          Inc(Cursor.Offset);
          ReplyStart.Address^ := Succ(ReplyStart.Address^);
          if ReplyStart.Address^ = Chr(InputLength) then Break;
          Inc(MaxWidth);
          GotoXY(MaxWidth, CursorY);
        end;
      end
      else GiveTimeSlice;
  end;
  lcolor(SavedColor);
  RestoreScreen(Screen);
end;

{ Modem timeout clock in hundredths of a second. }
{ Call GetTime from ModemClock. }
function ModemClock: LongInt;
var
  Hour, Minute, Second, Hundredth: Word;  { Hour, minute, second and hundredth for ModemClock }
begin
  GetTime(Hour, Minute, Second, Hundredth);
  ModemClock := Hundredth + LongInt(Second) * 100 + LongInt(Minute) * 6000 + LongInt(Hour) * 360000;
end;

{ Compute Current - Started for the caller. }
function ModemElapsed(Started, Current: LongInt): LongInt;
begin
  ModemElapsed := Current - Started;
end;

{ Update Limit and Started during ModemDelay. }
procedure ModemDelay(Tenths: Byte);
var
  Started, Elapsed, Limit: LongInt;  { Started, elapsed and limit for ModemDelay }
begin
  if Tenths > 0 then
  begin
    Limit := Tenths * 10;
    Started := ModemClock;
    repeat
      Elapsed := ModemElapsed(Started, ModemClock);
    until Elapsed >= Limit;
  end;
end;

{ Evaluate ModemReplyMatches using Copy and Reply. }
function ModemReplyMatches(Reply, Expected: String): Boolean;
begin
  ModemReplyMatches := (Copy(Reply, 1, Length(Expected)) = Expected) and
    (Length(Expected) > 0);
end;

{ Send modem command using Com_Flush_Rx. }
procedure SendModemCommand(Command: String);
var
  Index: Integer;  { Index into Command }
  C: Char;
begin
  Com_Flush_Rx;
  Index := 1;
  while Index <= Length(Command) do
  begin
    C := Command[Index];
    case C of
      '|':
        begin
          Com_Tx(#13);
          ModemDelay(Modem.Delay_Cmd);
        end;
      '~': ModemDelay(5);
      '^':
        if Index < Length(Command) then
        begin
          Inc(Index);
          C := Command[Index];
          case C of
            'A'..'Z': Com_Tx(Chr(Ord(C) - 64));
            else Dec(Index);
          end;
        end;
      else Com_Tx(C);
    end;
    Inc(Index);
  end;
  Com_Tx(#13);
  ModemDelay(Modem.Delay_Cmd);
end;

{ Return the result of allcaps. }
function ReadModemReply: String;
var
  Reserved: Integer;  { Reserved storage }
  C: Char;
  Reply: String;  { Reply for ReadModemReply }
  LastByte: LongInt;  { Last byte for ReadModemReply }
  Done: Boolean;  { Signals completion of the loop }
begin
  Reserved := 1;
  Reply := '';
  LastByte := ModemClock;
  Done := False;
  while not Done do
  begin
    if not Com_Rx_Empty then
    begin
      LastByte := ModemClock;
      C := Com_Rx;
      if (C <> #10) and (C <> #13) then
      begin
        Reply := Reply + C;
        if Length(Reply) = 255 then Done := True;
      end
      else if C = #13 then Done := True;
    end;
    if Reply = '' then Done := False;
    if ModemElapsed(LastByte, ModemClock) >= 100 then Done := True;
  end;
  ReadModemReply := allcaps(Reply);
  if inwfcmenu then DisplayModemReply(Reply);
end;

{ Return Succeeded after calling LogWaitingStatus. }
function InitializeWaitingModem: Boolean;
var
  Attempt, Response: Integer;  { Attempt and response for InitializeWaitingModem }
  Reply: String;  { Reply for InitializeWaitingModem }
  Succeeded: Boolean;  { Succeeded from ModemReplyMatches }
begin
  Succeeded := False;
  if Modem.Init <> '' then
  begin
    for Attempt := 1 to 3 do
    begin
      LogWaitingStatus('Initializing modem (' + cstrl(Attempt) + ')');
      SendModemCommand(Modem.Init);
      for Response := 1 to 5 do
      begin
        Reply := ReadModemReply;
        Succeeded := ModemReplyMatches(Reply, Modem.Code_OK);
        if Succeeded then Break;
      end;
      if Succeeded then Break;
    end;
  end
  else Succeeded := True;
  InitializeWaitingModem := Succeeded;
end;

{ Return Succeeded after calling Com_Lower_DTR. }
function resetmodem: Boolean;
var
  Attempt, Response: Integer;  { Attempt and response for resetmodem }
  Reply: String;  { Reply for resetmodem }
  Succeeded: Boolean;  { Succeeded from ModemReplyMatches }
begin
  Succeeded := False;
  if dtrdrop in Modem.Flags then
  begin
    Com_Lower_DTR;
    ModemDelay(Modem.Delay_DTR);
    Com_Raise_DTR;
  end;
  if Com_Carrier and (Modem.HangUp <> '') then
  begin
    Attempt := 1;
    repeat
      SendModemCommand(Modem.HangUp);
      for Response := 1 to 5 do
      begin
        Reply := ReadModemReply;
        Succeeded := ModemReplyMatches(Reply, Modem.Code_OK);
        if Succeeded then Break;
      end;
      Inc(Attempt);
    until (Attempt > 5) or Succeeded;
  end
  else Succeeded := True;
  resetmodem := Succeeded;
end;

{ Update Attempt and Response during TakePhoneOffHook. }
procedure TakePhoneOffHook;
var
  Succeeded: Boolean;  { Succeeded from ModemReplyMatches }
  Attempt, Response: Integer;  { Attempt and response for TakePhoneOffHook }
begin
  if Modem.OffHook <> '' then
  begin
    Attempt := 1;
    repeat
      SendModemCommand(Modem.OffHook);
      for Response := 1 to 5 do
      begin
        OffHookReply := ReadModemReply;
        Succeeded := ModemReplyMatches(OffHookReply, Modem.Code_OK);
        if Succeeded then Break;
      end;
      Inc(Attempt);
    until (Attempt > 5) or Succeeded;
  end;
end;

{ Test whether Baud > 0. }
function AnswerPhone(var Baud: LongInt; var Reliable: Boolean): Boolean;
var
  Attempt, RateIndex: Integer;  { Attempt and rate index for AnswerPhone }
  Key: Char;  { Key for AnswerPhone }
  Reply: String;  { Reply for AnswerPhone }
  Reserved: Word;  { Reserved storage }
  Done, ReservedFlag: Boolean;  { Done and reserved flag flag for AnswerPhone }
begin
  Baud := 0;
  if Modem.Answer <> '' then
  begin
    ModemDelay(Modem.Delay_Answer);
    SendModemCommand(Modem.Answer);
    Done := False;
    ReservedFlag := False;
    Attempt := 1;
    repeat
      if KeyPressed then
      begin
        Key := ReadKey;
        if (Key = #13) or (Key = ' ') or (Key = #27) then Done := True;
      end;
      if not Done then
      begin
        Reply := ReadModemReply;
        RateIndex := 25;
        repeat
          if SysopValues[RateIndex] > 0 then
            Done := ModemReplyMatches(Reply, Modem.Code_Connect[RateIndex]);
          if Done then
          begin
            Baud := SysopValues[RateIndex];
            Reliable := Pos(Modem.Code_ARQ, Reply) > 0;
          end;
          Dec(RateIndex);
        until (RateIndex = 0) or Done;
      end;
      Inc(Attempt);
    until (Attempt > 60) or Done;
  end;
  AnswerPhone := Baud > 0;
end;

{ Save waiting user using OpenFile. }
procedure SaveWaitingUser;
begin
  OpenFile(UserFile, 65, SizeOf(UserRec));
  Seek(UserFile, wfcuser);
  Write(UserFile, ThisUser);
  Close(UserFile);
end;

{ Load sysop and update CurrentUserNum. }
procedure loadsysop;
begin
  OpenFile(UserFile, 64, SizeOf(UserRec));
  Seek(UserFile, wfcuser);
  Read(UserFile, ThisUser);
  CurrentUserNum := wfcuser;
  Close(UserFile);
  readinmacros;
  InitLanguage(ThisUser.language, True);
end;

{ Initialize session and update board. }
procedure initsession;
begin
  board := 0;
  chatt := 0;
  CurrentFileAreaNum := 1;
  buf := '';
  ChatReasonText := '';
  curconf := '@';
  ChatCarry := '';
  ChatRequested := False;
  chatcall := False;
  cwindowon := False;
  ScanAreaLoad := False;
  shutupchatcall := False;
  useron := False;
  showkludge := False;
  pap := 0;
  readboard := -1;
  readuboard := -1;
end;

{ Initialize vars and update tshuttlelogon. }
procedure initvars;
begin
  initsession;
  RegisteringUser := False;
  tshuttlelogon := 0;
  HangUp := False;
  next := False;
  timecheck := False;
  inwfcmenu := True;
  outcom := False;
  logoffnow := False;
  hxlogoff := False;
end;

{ Prepare modem and update NeedFossilIdent. }
procedure PrepareModem;
begin
  if not localioonly and FossilActive then
  begin
    if NeedFossilIdent then
    begin
      LogWaitingStatus(FossilIdent);
      NeedFossilIdent := False;
    end;
    if Com_Carrier then
      if resetmodem then ;
    if not InitializeWaitingModem then
    begin
      WaitingCaption := 'Error  ';
      LogWaitingStatus('ERROR INITIALIZING MODEM');
    end
    else
    begin
      LogWaitingStatus('Waiting for caller');
      WaitingCaption := 'Waiting';
    end;
    RefreshWaitingScreen;
    LastModemInit := ltime;
  end;
  PhoneOffHook := False;
end;

{ Set phone off hook using LogWaitingStatus. }
procedure SetPhoneOffHook;
begin
  if not localioonly and FossilActive then
  begin
    LogWaitingStatus('Taking phone offhook');
    TakePhoneOffHook;
    PhoneOffHook := True;
    WaitingCaption := 'Offhook';
    RefreshWaitingScreen;
  end;
end;

{ Update RemoteSession and WaitingCaption during ReceiveWaitingCall. }
function ReceiveWaitingCall: Boolean;
begin
  ReceiveWaitingCall := False;
  RemoteSession := False;
  if not localioonly and FossilActive then
  begin
    LogWaitingStatus('Answering incoming call');
    if AnswerPhone(IncomingBaud, TransferRateBoost) then
    begin
      ReceiveWaitingCall := True;
      RemoteSession := True;
      WaitingCaption := 'Connect';
      RefreshWaitingScreen;
    end
    else LogWaitingStatus('Failed Connect');
    LastConnection := ltime;
  end;
end;

{ Test whether Password = Config.SysOpPW. }
function localpw: Boolean;
var
  Password: String[20];  { Password for localpw }
  Reserved: array[1..256] of Byte;  { Reserved storage }
begin
  if Config.LocalSec or not localkeys then
  begin
    if localkeys then
      DrawWaitingPrompt(WaitingNotice[31], Password, 16, 20, True, False, 30)
    else DrawWaitingPrompt(WaitingNotice, Password, 46, 20, True, False, 30);
    localpw := Password = Config.SysOpPW;
  end
  else localpw := True;
end;

{ Check waiting events and update RedrawWaiting. }
procedure CheckWaitingEvents;
var
  Index, ReturnCode: Integer;  { Index and return code for CheckWaitingEvents }
  Found: Boolean;  { Found from checkeventtime }

  { Run waiting event and update LastExec. }
  procedure RunWaitingEvent(EventIndex: Integer);
  var
    Reserved: Integer;  { Reserved storage }
  begin
    if EventIndex > 0 then
      with EventList^[EventIndex] do LastExec := ltime;
    Rewrite(EventFile);
    Write(EventFile, EventList^);
    Close(EventFile);
    with EventList^[EventIndex] do
    begin
      if BusyDuring in Flags then SetPhoneOffHook else PrepareModem;
      LogWaitingStatus('Event ' + cstrl(EventIndex) + '-' + EType + ' "' + Desc + '"');
      sl1('');
      sl1('Event >>> "' + Desc + '" on ' + FormatTimeStamp('%m/%d/%Y at %h:%n:%s', ltime));
    end;
  end;

begin
  Found := False;
  for Index := 0 to 15 do
    with EventList^[Index] do
      if (Active in Flags) and (Desc <> '') then
      begin
        Found := checkeventtime(Index);
        if Found then
          case EType of
            'O':
              begin
                update_nodeid(NodeNumber, 2);
                update_node(NodeNumber, 'OS Event', 'OS Event', '', '', 0, 0, -1);
                RunWaitingEvent(Index);
                cls;
                SetCursor(True);
                shelldos(False, Config.SwapOnEvent, ExecData, StartDir, '', ReturnCode);
                SetCursor(False);
                sl1('>>> Returned from "' + Desc + '" on ' +
                  FormatTimeStamp('%m/%d/%Y at %h:%n:%s', ltime));
                LogWaitingStatus('Event Complete');
                RedrawWaiting := True;
                PrepareModem;
              end;
            'E':
              begin
                update_nodeid(NodeNumber, 4);
                update_node(NodeNumber, 'External Event', 'External Event', '', '', 0, 0, -1);
                RunWaitingEvent(Index);
                SetCursor(True);
                ExitRequested := True;
                BBSExitLevel := value(ExecData);
              end;
          end;
      end;
end;

{ Update SavedArea and SavedLastArea during MessageQuickAccess. }
procedure MessageQuickAccess;
var
  SavedArea: Integer;  { Saved area for MessageQuickAccess }
  SavedLastArea: Word;  { Saved last area for MessageQuickAccess }
  Key: Char;  { Key for MessageQuickAccess }
  PauseAfter: Boolean;  { Pause after flag for MessageQuickAccess }
begin
  SavedArea := board;
  SavedLastArea := ThisUser.LastMsg;
  PauseAfter := True;
  curconf := '@';
  ScanAreaLoad := True;
  COMMON.newcomptables;
  loadboard(0);
  repeat
    sysophead('Message System Quick-Access Menu');
    sprint('`0FMessage System:');
    keyprompt(30, 11, '[Previous area', ']Next area');
    keyprompt(30, 11, 'AChange message area', 'Read messages');
    keyprompt(30, 11, 'Browse nodelist', 'Scan messages');
    keyprompt(30, 11, 'LReset last-read pointers', 'WRead waiting messages');
    keyprompt(30, 11, 'NRead new messages', 'ZToggle NewScan areas');
    keyprompt(30, 11, 'Post message', '!Message area statistics');
    nl;
    sprint('`0FQWK Offline Mail System:');
    keyprompt(30, 11, '1Download QWK packet', '3Toggle QWK scan areas');
    keyprompt(30, 11, '2Upload REP reply packet', '');
    nl;
    lprompt('`09[`0E~MB`0E #~MN`09]~SMCommand (Q=Quit): `0B');
    onek(Key, 'Q[]ABNLPRSWZ123!');
    if Key in ['3', 'A', 'Q', 'Z'..'[', ']'] then PauseAfter := False;
    case Key of
      '[': if board > 0 then mbasechange('-');
      ']': if numboards - 1 > board then mbasechange('+');
      'A': mbasechange('');
      'B': nlsearch('');
      'N': nscan('', 7);
      'P': post(board);
      'R': scanmessages(board);
      'S': stitles(board);
      'W': nscan('', 4);
      'Z': chbds(False);
      '!': mbasestats;
      '1': sendqwk;
      '2': recieverep;
      '3': chbds(True);
      'L': datescan;
    end;
    if PauseAfter then pausemsg('');
    PauseAfter := True;
  until Key = 'Q';
  ScanAreaLoad := False;
  board := SavedArea;
  ThisUser.LastMsg := SavedLastArea;
  loadboard(board);
  COMMON.newcomptables;
end;

{ Update useron and SavedArea during FileQuickAccess. }
procedure FileQuickAccess;
var
  SavedArea, SavedLastArea: Integer;  { Saved area and saved last area for FileQuickAccess }
  Key: Char;  { Key for FileQuickAccess }
  PauseAfter: Boolean;  { Pause after flag for FileQuickAccess }
begin
  useron := False;
  SavedArea := CurrentFileAreaNum;
  SavedLastArea := ThisUser.LastFile;
  newdate := runix(ThisUser.LastDate);
  PauseAfter := True;
  curconf := '@';
  ScanAreaLoad := True;
  COMMON.newcomptables;
  loadfileboard(0);
  repeat
    sysophead('File System Quick-Access Menu');
    sprint('`0FFile System:');
    keyprompt(30, 11, '[Previous area', ']Next area');
    keyprompt(30, 11, 'AChange file area', 'PLimiting date');
    keyprompt(30, 11, 'File search', 'Text search');
    keyprompt(30, 11, 'Information on file', 'WView archive interior');
    keyprompt(30, 11, 'List files', 'ZToggle NewScan areas');
    keyprompt(30, 11, 'NFile NewScan', '$Raw directory listing');
    nl;
    sprint('`0FUpdate Commands:');
    keyprompt(30, 11, 'Convert file format', 'Sort files');
    keyprompt(30, 11, 'Description import', 'Upload files');
    keyprompt(30, 11, 'Edit files', 'Validate files');
    keyprompt(30, 11, 'Gifspecs update', '!Update file stats');
    keyprompt(30, 11, 'Recalculate file points', '');
    nl;
    lprompt('`09[`0E~FB`0E #~FN`09]~SMCommand (Q=Quit): `0B');
    onek(Key, 'Q[]ACFTLNPWZERSUDVIG!$');
    if Key in ['A', 'Q', 'Z'..'[', ']'] then PauseAfter := False;
    case Key of
      '[': if CurrentFileAreaNum > 0 then fbasechange('-');
      ']': if maxulb - 1 > CurrentFileAreaNum then fbasechange('+');
      'A': fbasechange('');
      'C': rezipstuff;
      'F': search;
      'T': searchd;
      'L': listfiles;
      'N': nf('');
      'P': pointdate;
      'W': lfii(True);
      'Z': setdirs;
      'I': getfileinfo;
      'E': editfiles;
      'S': sort;
      'U': uploadall;
      'V': testfiles;
      'D': adddiz;
      'G': addgifspecs;
      'R': recalcpoints;
      '!': validatefiles;
      '$': dirf(True);
    end;
    if PauseAfter then pausemsg('');
    PauseAfter := True;
  until Key = 'Q';
  ScanAreaLoad := False;
  CurrentFileAreaNum := SavedArea;
  ThisUser.LastFile := SavedLastArea;
  loadfileboard(CurrentFileAreaNum);
  COMMON.newcomptables;
end;

{ Update LastConnection and ScreenBlanked during wfcmenus. }
procedure wfcmenus;
var
  Connected: Boolean;  { Connected flag for wfcmenus }
begin
  LastConnection := ltime;
  ScreenBlanked := False;
  IdleTimer := 0;
  LastConnectPrompt := 0;
  LastDisplayedMinute := 0;
  Connected := False;
  ReceivedRing := False;
  CurrentUserNum := -1;
  initvars;
  if iport = 2 then
  begin
    WriteLn(#10'++ FOSSIL driver not detected!');
    SetCursor(True);
    Halt(1);
  end;
  TextAttr := 7;
  ClrScr;
  term_ready(True);
  Randomize;
  if PresetBaud > -1 then
  begin
    if PresetBaud = 0 then
    begin
      Connected := True;
      IncomingBaud := 0;
      LocalLogin := True;
      PresetBaud := -1;
    end
    else if not Com_Carrier then
    begin
      IncomingBaud := 0;
      ExitRequested := True;
      SetCursor(True);
    end
    else
    begin
      Connected := True;
      IncomingBaud := PresetBaud;
      PresetBaud := -1;
    end;
  end
  else
  begin
    IncomingBaud := 0;
    DrawWaitingLayout(True);
    PrepareModem;
    loadsysop;
    SysOpAvailable := sysop;
    update_nodeid(NodeNumber, 0);
    if localioonly or (Modem.ComPort = 0) then
      update_node(NodeNumber, '', '', '', '', 0, 0, -1)
    else update_node(NodeNumber, '', '', '', '', 0, Modem.WaitBaud, -1);
    RingCount := 0;

    while not Connected and not ExitRequested do
    begin
      WaitingBaudText := 'KB';
      RemoteSession := False;
      WaitingCommand := #0;
      SetCursor(False);
      if (not ScreenBlanked) and (Config.WFCBlankTime > 0) then
        if (ltime - LastConnection) >= Config.WFCBlankTime * 60 then
        begin
          ClrScr;
          ScreenBlanked := True;
        end;
      CheckWaitingEvents;
      RefreshWaitingClock;
      if (ltime - LastModemInit) > Modem.ReinitTime * 60 then
        if not PhoneOffHook then PrepareModem;

      if not PhoneOffHook and not Com_Rx_Empty then
      begin
        OffHookReply := ReadModemReply;
        if OffHookReply <> '' then
          if ModemReplyMatches(OffHookReply, Modem.Code_Ring) then
          begin
            if (Modem.AnsRings > 1) and (ltime - LastRing > Modem.AnsReset) then
              RingCount := 0;
            LastRing := ltime;
            Inc(RingCount);
            if RingCount >= Modem.AnsRings then
              if ReceiveWaitingCall then
              begin
                Connected := True;
                ReceivedRing := True;
              end;
          end;
      end
      else if KeyPressed then
      begin
        initvars;
        WaitingCommand := UpCase(inkey);
        if WaitingCommand <> #0 then
        begin
          if ScreenBlanked then
          begin
            ScreenBlanked := False;
            DrawWaitingLayout(True);
            LastConnection := ltime;
          end;
          TextAttr := 7;
          SetCursor(True);
          if WaitingCommand = #27 then
            DrawWaitingPrompt(CommandPopup, WaitingCommand, 252, 1, False, True, 30);
          if WaitingCommand in ['C', 'F', 'L', 'M', 'Q', 'S', 'T', 'Z'] then
            if not localpw then
            begin
              LogWaitingStatus('>>BAD SYSOP PASSWORD<<');
              WaitingCommand := #0;
            end;
          RedrawWaiting := False;
          macok := True;
          case WaitingCommand of
            '!':
              begin
                LastConnection := 0;
                WaitingCommand := #0;
              end;
            'A': if ReceiveWaitingCall then Connected := True;
            'C':
              begin
                LogWaitingStatus('Viewed Caller Listing');
                cls;
                todayscallers('0');
                pausemsg('');
                RedrawWaiting := True;
              end;
            'F':
              begin
                LogWaitingStatus('File Section');
                FileQuickAccess;
                RedrawWaiting := True;
              end;
            'I': ;
            'H', '+': PrepareModem;
            'L':
              begin
                LogWaitingStatus('Viewed SysOp Logs');
                cls;
                showlogs;
                pausemsg('');
                RedrawWaiting := True;
              end;
            'M':
              begin
                LogWaitingStatus('Message Section');
                MessageQuickAccess;
                RedrawWaiting := True;
              end;
            'O': SetPhoneOffHook;
            'Q':
              begin
                BBSExitLevel := StartupSuccessLevel;
                HangUp := True;
                ExitRequested := True;
                Connected := True;
              end;
            'S':
              begin
                SaveWaitingUser;
                LogWaitingStatus('System Configuration');
                COMMON.newcomptables;
                configmenu;
                RedrawWaiting := True;
                loadsysop;
              end;
            'T':
              begin
                SaveWaitingUser;
                LogWaitingStatus('System Manager');
                COMMON.newcomptables;
                managermenu;
                RedrawWaiting := True;
                loadsysop;
              end;
            'W':
              begin
                LogWaitingStatus('Viewed Who''s Online');
                cls;
                WhosOnline;
                pausemsg('');
                RedrawWaiting := True;
              end;
            'Z':
              begin
                LogWaitingStatus('Viewed History Logs');
                cls;
                zlog;
                pausemsg('');
                RedrawWaiting := True;
              end;
            ' ':
              begin
                WasOffHook := PhoneOffHook;
                if Config.OffHookLocalLogon and not PhoneOffHook then SetPhoneOffHook;
                DrawWaitingPrompt(LoginPrompt, LoginKey, 38, 1, True, False, 30);
                if (LoginKey = 'F') or (LoginKey = 'S') then
                begin
                  if Config.LocalSec then LoginKey := 'Y'
                  else if LoginKey = 'F' then tshuttlelogon := 1
                  else tshuttlelogon := 2;
                end;
                LocalLogin := (LoginKey = 'Y') or (LoginKey = 'F') or (LoginKey = 'S');
                if not LocalLogin then
                begin
                  if Config.OffHookLocalLogon and not WasOffHook then PrepareModem;
                  PhoneOffHook := WasOffHook;
                end
                else
                begin
                  if LoginKey = 'S' then LogWaitingStatus('% SysOp Login')
                  else LogWaitingStatus('% Local Login');
                  Connected := True;
                end;
              end;
            else
              begin
                WaitingCommand := #0;
                Sound(225);
                Delay(20);
                NoSound;
              end;
          end;
          DrawWaitingLayout(RedrawWaiting);
          if (WaitingCommand <> #0) and not ExitRequested then LastConnection := ltime;
          macok := False;
        end;
      end
      else GiveTimeSlice;
    end;
  end;

  if LocalLogin or (IncomingBaud > 0) then
  begin
    if IncomingBaud = 0 then WaitingBaudText := 'KB'
    else
    begin
      WaitingBaudText := cstrl(IncomingBaud);
      RemoteSession := True;
    end;
    update_nodeid(NodeNumber, 3);
    update_node(NodeNumber, LangStr(1903), LangStr(1903), '', LangStr(1904), 0, IncomingBaud, -1);
    chatt := 0;
    shutupchatcall := False;
    chatcall := False;
    Com_Flush_Rx;
    if RemoteSession then
    begin
      Com_Flush_Rx;
      term_ready(True);
      outcom := True;
      if Modem.LockedBaud = 0 then Com_Set_Speed(value(WaitingBaudText))
      else Com_Set_Speed(Modem.LockedBaud);
      LastConnection := ltime;
      LastConnectPrompt := 0;
      LastDisplayedMinute := 0;
      LoginKey := #0;
      if ReceivedRing then
        repeat
          if ltime - LastConnectPrompt >= 1 then
          begin
            pr1(mci(LangStr(103)));
            LastConnectPrompt := ltime;
          end;
          if not Com_Rx_Empty then LoginKey := Com_Rx;
        until (LoginKey <> #0) or (ltime - LastConnection > 5);
    end
    else
    begin
      term_ready(False);
      outcom := False;
    end;
    ClrScr;
    nl;
    nl;
    timeon := ltime;
    Com_Flush_Rx;
    lil := 0;
    beepend := False;
    inwfcmenu := False;
    wantout := True;
    SetCursor(True);
    if WaitingBaudText <> 'KB' then
    begin
      lprintn(102);
      if TransferRateBoost then lprintn(101);
      if (value(WaitingBaudText) < Config.MinBaud) or
        (value(WaitingBaudText) < NodeData.LogonBPS) then
      begin
        lprintn(104);
        sl1('Caller did not meet minimum baudrate.');
        HangUp := True;
      end;
    end
    else lprintn(100);
  end;
  if CurrentUserNum <> -1 then SaveWaitingUser;
  CurrentUserNum := -1;
  FillChar(ThisUser, SizeOf(ThisUser), 0);
end;

end.
