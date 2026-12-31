{ Window output and history retrieval. }
unit Common2;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure WriteWindowText(S: String);
procedure commandline(S: String);
procedure commandinput(Prompt: String; var Answer: String);
function getwindysize(WindowType: Integer): Integer;
procedure RestoreUserWindow;
procedure schangewindow(Redraw: Boolean; WindowType: Integer);
procedure sclearwindow;
procedure SetStatusWindow(Show: Boolean; WindowType: Integer);
procedure RestoreConsoleColor;
function ratiostr(First, Second: LongInt): String;
procedure WriteWindowTextAt(X, Y: Integer; S: String);
procedure ReadHistoryEntry(var Entry: HistoryRec; DaysAgo: Byte);
procedure ChangeLoggingMode;
procedure CaptureScreen;
procedure AdjustUserValidation;
procedure DecreaseUserTime(Minutes: Integer);
procedure IncreaseUserTime(Minutes: Integer);
procedure DisplayFileToUser;
procedure SysOpKeys(Key: Char);
procedure GotoWindowRow(Column, FromBottom: Integer);
procedure tleft;
procedure topscr;

implementation

uses
  WFCMENU, Common1, Crt, CUser, Doors, FileQue, Fossil, MailRead,
  Misc1, MiscX, ProtList, SysOp3;

{ Write window text and update Last. }
procedure WriteWindowText(S: String);
var
  Last, Index: Integer;  { Last and index for WriteWindowText }
begin
  Index := 1;
  Last := Length(S);
  while Index <= Last do
  begin
    if (S[Index] = #3) and (Index < Last) then
    begin
      if not Config.MonoScreen then TextColor(Ord(S[Index + 1]));
      Inc(Index);
    end
    else
    begin
      {$I+}
      Write(S[Index]);
      {$I-}
    end;
    Inc(Index);
  end;
end;

{ Write window text at using WriteWindowText. }
procedure WriteWindowTextAt(X, Y: Integer; S: String);
begin
  GotoXY(X, Y);
  WriteWindowText(S);
end;

{ Read history entry using OpenFile. }
procedure ReadHistoryEntry(var Entry: HistoryRec; DaysAgo: Byte);
begin
  FillChar(Entry, SizeOf(Entry), 0);
  OpenFile(HistoryFile, $40, SizeOf(Entry));
  {$I+}
  if FileSize(HistoryFile) - 1 - DaysAgo > 0 then
  begin
    Seek(HistoryFile, FileSize(HistoryFile) - 1 - DaysAgo);
    Read(HistoryFile, Entry);
  end;
  Close(HistoryFile);
  {$I-}
end;

{ Change logging mode using commandline. }
procedure ChangeLoggingMode;
var
  Key: Char;  { Key for ChangeLoggingMode }
begin
  commandline(' Log options - [T]rap activity [C]hat buffering');
  Key := UpCase(GetKey);
  case Key of
    'C':
      begin
        commandline(' Auto chat buffering - [O]ff [S]eperate [M]ain (CHAT.MSG)');
        Key := UpCase(GetKey);
        if Key in ['M', 'O', 'S'] then ChatFile(False);
        case Key of
          'O': ThisUser.Status := ThisUser.Status - [ChatAuto, ChatSeparate];
          'S': ThisUser.Status := ThisUser.Status + [ChatAuto, ChatSeparate];
          'M': ThisUser.Status := ThisUser.Status + [ChatAuto] - [ChatSeparate];
        end;
        if (Key = 'S') or (Key = 'M') then ChatFile(True);
      end;
    'T':
      begin
        commandline(' Activity trapping - [O]ff [S]eperate [M]ain (TRAP.MSG)');
        Key := UpCase(GetKey);
        if Key in ['M', 'O', 'S'] then
          if trapping then
          begin
            {$I+}
            Close(trapfile);
            {$I-}
            trapping := False;
          end;
        case Key of
          'O': ThisUser.Status := ThisUser.Status - [TrapActivity, TrapSeparate];
          'S': ThisUser.Status := ThisUser.Status + [TrapActivity, TrapSeparate];
          'M': ThisUser.Status := ThisUser.Status + [TrapActivity] - [TrapSeparate];
        end;
        if (Key = 'S') or (Key = 'M') then inittrapfile;
      end;
  end;
  commandline('');
end;

{ Update Opened and FileName during CaptureScreen. }
procedure CaptureScreen;
var
  FileName: String[50];  { File name for CaptureScreen }
  CaptureFile: Text;  { File opened using FileName }
  Opened: Boolean;  { Opened flag for CaptureScreen }
  Key: Char;  { Key for CaptureScreen }
begin
  Opened := False;
  FileName := '';
  commandinput(' Capture path & filename: ', FileName);
  if FileName <> '' then
  begin
    Assign(CaptureFile, FileName);
    OpenFile(CaptureFile, -1, 0);
    {$I+}
    case IOResult of
      0:
        begin
          commandline(' File exists - [A]ppend, [O]verwrite or [Q]uit');
          Key := UpCase(GetKey);
          if Key <> 'Q' then
          begin
            if Key = 'O' then Rewrite(CaptureFile) else Append(CaptureFile);
            Opened := True;
          end;
        end;
      2:
        begin
          Rewrite(CaptureFile);
          Opened := True;
        end;
    end;
    if Opened then
    begin
      screendump(CaptureFile);
      Close(CaptureFile);
      commandline(' Screen captured to "' + FileName + '".');
      syslog('++ SysOp captured screen to file "' + FileName + '".');
    end;
    {$I-}
  end;
  if not Opened then commandline(' Screen capture aborted.');
end;

{ Update Level during AdjustUserValidation. }
procedure AdjustUserValidation;
var
  Level: Char;  { Level for AdjustUserValidation }
begin
  commandline(' Upgrade to which level? (A-Z) : ');
  Level := UpCase(GetKey);
  if Level in ['A'..'Z'] then
  begin
    ReadValidationLevel(Level);
    if CurrentLevel.Desc <> '' then
    begin
      autoval(ThisUser, CurrentUserNum, True, Level);
      topscr;
      commandline(' User level upgraded to ' + Level + ' ' + CurrentLevel.Desc);
      syslog(' User level upgraded to ' + Level + ' ' + CurrentLevel.Desc);
    end
    else commandline(' Validation level ' + Level + ' does not exist.');
  end
  else commandline(' Validation level not changed.');
end;

{ Update SavedPause and inchat during DecreaseUserTime. }
procedure DecreaseUserTime(Minutes: Integer);
var
  SavedPause: Boolean;  { Saved pause flag for DecreaseUserTime }
begin
  SavedPause := inchat;
  inchat := True;
  Dec(ThisUser.TLToday, Minutes);
  commandline(' Decreased user timeleft by ' + cstrl(Minutes) +
    ', TL = ' + cstrl(nsl div 60));
  tleft;
  inchat := SavedPause;
end;

{ Update SavedPause and inchat during IncreaseUserTime. }
procedure IncreaseUserTime(Minutes: Integer);
var
  SavedPause: Boolean;  { Saved pause flag for IncreaseUserTime }
begin
  SavedPause := inchat;
  inchat := True;
  if ThisUser.TLToday < 32000 then Inc(ThisUser.TLToday, Minutes);
  commandline(' Increased user timeleft by ' + cstrl(Minutes) +
    ', TL = ' + cstrl(nsl div 60));
  tleft;
  inchat := SavedPause;
end;

{ Display file to user using commandinput. }
procedure DisplayFileToUser;
var
  FileName: String[50];  { File name for DisplayFileToUser }
begin
  commandinput(' Filename: ', FileName);
  if FileName <> '' then
  begin
    printf(FileName);
    if PrintfOk then commandline(' File not found ("' + FileName + '").')
    else
    begin
      nl;
      syslog('++ SysOp displayed file "' + FileName + '".');
      commandline(' Displayed file "' + FileName + '".');
    end;
  end;
end;

{ Update buf and ChatRequested during SysOpKeys. }
procedure SysOpKeys(Key: Char);
var
  UnusedFlag, SavedPause, SavedRemote, SavedOut, SavedDisplay: Boolean;  { Reserved storage }
  Index: Integer;  { Index into Macro }
begin
  case Key of
    #$10:
      begin
        doneafternext := not doneafternext;
        tleft;
      end;
    #$24:
      if localpw then
      begin
        SetCursor(True);
        sysopshell(False);
      end;
    #$19: CaptureScreen;
    #$3B..#$44:
      begin
        Index := Ord(Key) - $3B + 1;
        if (SysOpMacros.Macro[Index] <> '') and (SysOpMacros.Macro[Index][1] = '#') then
          shelldos(True, Config.SwapOnSysBat,
            substitute(Copy(SysOpMacros.Macro[Index], 2, 255), #13, #13#10), '',
            'Executing SysOp Function Key Macro F' + cstrl(Index), Index)
        else buf := buf + SysOpMacros.Macro[Index];
      end;
  end;
  if not inwfcmenu then
    case Key of
      #$1E:
        begin
          ChatRequested := False;
          ChatReasonText := '';
          ThisUser.Status := ThisUser.Status - [Alert];
          tleft;
        end;
      #$30:
        begin
          beepend := not beepend;
          SavedPause := inchat;
          inchat := True;
          tleft;
          inchat := SavedPause;
        end;
      #$2E:
        if inchat then
        begin
          inchat := False;
          ChatReasonText := '';
        end
        else Chat;
      #$20:
        begin
          ClrScr;
          lcolor(11);
          wantout := not wantout;
          {$I+}
          WriteLn('Local display toggled ' + allcaps(onoff(wantout)));
          {$I-}
          SetCursor(wantout);
        end;
      #$12, #$16:
        if useron and (not inuseredit) then
        begin
          SavedDisplay := wantout;
          wantout := False;
          if Key = #$12 then wait(True);
          SavedRemote := RemoteSession;
          RemoteSession := False;
          SavedOut := outcom;
          outcom := False;
          wantout := SavedDisplay;
          inuseredit := True;
          uedit(CurrentUserNum, False);
          inuseredit := False;
          SavedDisplay := wantout;
          wantout := False;
          outcom := SavedOut;
          RemoteSession := SavedRemote;
          if Key = #$12 then wait(False);
          wantout := SavedDisplay;
        end;
      #$21: ChangeLoggingMode;
      #$22:
        repeat
          outchar(#7);
          commandline(' Paging user . . . ');
          Delay(100);
          commandline('');
          checkhangup;
        until (not ScriptInputIdle) or HangUp;
      #$23: HangUp := True;
      #$17:
        if useron then
        begin
          ScanAreaLoad := not ScanAreaLoad;
          if Config.CompressBases then newcomptables;
          commandline(' Conferencing is now ' + aonoff(ScanAreaLoad, 'IGNORED.', 'ENABLED.'));
        end;
      #$25:
        if not inuseredit then
          if not Com_Carrier then commandline(' No carrier detected!')
          else
          begin
            if outcom then
              if RemoteSession then RemoteSession := False
              else if Com_Carrier then RemoteSession := True;
            if RemoteSession then commandline(' User keyboard ON.')
            else commandline(' User keyboard OFF.');
            Com_Flush_Rx;
          end;
      #$26: cls;
      #$32: DisplayFileToUser;
      #$18:
        if not inuseredit then
          if outcom then
          begin
            SavedDisplay := wantout;
            wantout := False;
            wait(True);
            wantout := SavedDisplay;
            commandline(' User screen OFF '#179' User keyboard OFF');
            outcom := False;
            RemoteSession := False;
          end
          else if not Com_Carrier then commandline(' No carrier detected!')
          else
          begin
            commandline(' User screen ON '#179' User keyboard ON');
            outcom := True;
            RemoteSession := True;
            SavedDisplay := wantout;
            wantout := False;
            wait(False);
            wantout := SavedDisplay;
          end;
      #$13: if useron then topscr;
      #$1F:
        if useron then
        begin
          TemporarySysOp := not TemporarySysOp;
          if Config.CompressBases then newcomptables;
          topscr;
          if not TemporarySysOp then commandline(' Normal access restored.')
          else commandline(' Temporary SysOp access granted.');
          if Config.CompressBases then newcomptables;
        end;
      #$14:
        if cwindowon then
        begin
          Index := SystemSettings.CurWindow;
          SetStatusWindow(False, 0);
          if ReadSystemSettings then
          begin
            SystemSettings.IsTopWindow := not SystemSettings.IsTopWindow;
            WriteSystemSettings;
          end;
          cwindowon := True;
          SetStatusWindow(True, Index);
        end;
      #$2F: if useron then AdjustUserValidation;
      #$11:
        if useron then
          if not SystemSettings.WindowOn then
          begin
            SetStatusWindow(True, 0);
            cwindowon := True;
          end
          else SetStatusWindow(False, 0);
      #$2D: exiterrorlevel;
      #$2C:
        if useron then
        begin
          if not SystemSettings.WindowOn then
          begin
            SetStatusWindow(True, 0);
            cwindowon := True;
          end;
          topwin := 6;
          topscr;
        end;
      #$4B:
        if useron and (topwin > 1) then
        begin
          Dec(topwin);
          topscr;
        end;
      #$4D:
        if useron and (topwin < 7) then
        begin
          Inc(topwin);
          topscr;
        end;
      #$51: if useron then DecreaseUserTime(5);
      #$50: if useron then DecreaseUserTime(1);
      #$49: IncreaseUserTime(5);
      #$48: IncreaseUserTime(1);
    end;
end;

{ Retrieve windysize. }
function getwindysize(WindowType: Integer): Integer;
begin
  case WindowType of
    0: getwindysize := 0;
    1: getwindysize := 4;
  end;
end;

{ Restore user window using SetWindow. }
procedure RestoreUserWindow;
begin
  if cwindowon then
    if SystemSettings.IsTopWindow then
      SetWindow(1, getwindysize(SystemSettings.CurWindow) + 1, 80, ScreenRows)
    else
      SetWindow(1, 1, 80, ScreenRows - getwindysize(SystemSettings.CurWindow));
end;

{ Update SavedX and SavedY during commandline. }
procedure commandline(S: String);
var
  Row: Integer;  { Row from getwindysize }
  SavedX, SavedY, SavedAttr: Byte;  { Saved x, saved y and saved attribute for commandline }
begin
  if (not useron) and (not inwfcmenu) then Exit;
  SavedX := WhereX;
  SavedY := WhereY;
  SavedAttr := TextAttr;
  SetWindow(1, 1, 80, ScreenRows);
  if cwindowon then
  begin
    if SystemSettings.IsTopWindow then Row := getwindysize(SystemSettings.CurWindow)
    else Row := ScreenRows + 1 - getwindysize(SystemSettings.CurWindow);
  end
  else Row := 1;
  GotoXY(1, Row);
  if Config.MonoScreen then TextAttr := $70
  else TextAttr := $1F;
  ClrEol;
  {$I+}
  Write(S);
  {$I-}
  RestoreUserWindow;
  GotoXY(SavedX, SavedY);
  TextAttr := SavedAttr;
end;

{ Update SavedX and SavedY during commandinput. }
procedure commandinput(Prompt: String; var Answer: String);
var
  Row: Integer;  { Row from getwindysize }
  SavedX, SavedY, SavedAttr: Byte;  { Saved x, saved y and saved attribute for commandinput }
begin
  SavedX := WhereX;
  SavedY := WhereY;
  SavedAttr := TextAttr;
  SetWindow(1, 1, 80, ScreenRows);
  if cwindowon then
  begin
    if SystemSettings.IsTopWindow then Row := getwindysize(SystemSettings.CurWindow)
    else Row := ScreenRows + 1 - getwindysize(SystemSettings.CurWindow);
  end
  else Row := 1;
  GotoXY(1, Row);
  if Config.MonoScreen then TextAttr := $70
  else TextAttr := $1F;
  ClrEol;
  {$I+}
  Write(Prompt);
  {$I-}
  local_input(Answer, 78 - WhereX);
  commandline('');
  RestoreUserWindow;
  GotoXY(SavedX, SavedY);
  TextAttr := SavedAttr;
end;

{ Clear window row using ClrEol. }
procedure ClearWindowRow(Row: Integer);
begin
  GotoXY(1, Row);
  ClrEol;
end;

{ Update SystemSettings.CurWindow and SavedX during sclearwindow. }
procedure sclearwindow;
var
  Row: Integer;
  SavedX, SavedY, SavedAttr: Byte;  { Saved x, saved y and saved attribute for sclearwindow }
begin
  if (not cwindowon) or (not useron) or (not SystemSettings.WindowOn) then Exit;
  if (SystemSettings.CurWindow < 1) or (SystemSettings.CurWindow > 7) then SystemSettings.CurWindow := 1;
  SavedX := WhereX;
  SavedY := WhereY;
  SavedAttr := TextAttr;
  SetCursor(False);
  SetWindow(1, 1, 80, ScreenRows);
  TextAttr := 7;
  if not SystemSettings.IsTopWindow then
    for Row := ScreenRows + 1 - getwindysize(SystemSettings.CurWindow) to ScreenRows do
      ClearWindowRow(Row)
  else
  begin
    GotoXY(1, 1);
    for Row := 1 to getwindysize(SystemSettings.CurWindow) do DelLine;
  end;
  cwindowon := False;
  GotoXY(SavedX, SavedY);
  TextAttr := SavedAttr;
  SetCursor(True);
end;

{ Update SavedX and SavedY during schangewindow. }
procedure schangewindow(Redraw: Boolean; WindowType: Integer);
var
  Row, TopRow, BottomRow, ScrollRows: Integer;  { Row, top row, bottom row and scroll rows for schangewindow }
  SavedX, SavedY, SavedAttr: Byte;  { Saved x, saved y and saved attribute for schangewindow }
begin
  if ((not useron) and (not Redraw)) or (not SystemSettings.WindowOn) then Exit;
  SavedX := WhereX;
  SavedY := WhereY;
  SavedAttr := TextAttr;
  if not Redraw then Redraw := SystemSettings.CurWindow <> WindowType;
  if cwindowon and (getwindysize(WindowType) <> getwindysize(SystemSettings.CurWindow)) then
    sclearwindow;
  SetCursor(False);
  if not SystemSettings.IsTopWindow then
  begin
    if Redraw and (WindowType = 1) then
    begin
      SetWindow(1, 1, 80, ScreenRows);
      GotoXY(1, ScreenRows);
      if SavedY > ScreenRows - getwindysize(WindowType) then
      begin
        ScrollRows := getwindysize(WindowType) - (ScreenRows - SavedY);
        {$I+}
        for Row := 1 to ScrollRows do WriteLn;
        {$I-}
        Dec(SavedY, ScrollRows);
      end;
    end;
    GotoXY(SavedX, SavedY);
  end
  else if Redraw and (WindowType = 1) then
  begin
    SetWindow(1, 1, 80, ScreenRows);
    if SavedY <= ScreenRows - getwindysize(WindowType) then
      ScrollRows := getwindysize(WindowType) + 1
    else
      ScrollRows := ScreenRows + 1 - SavedY;
    if ScrollRows >= 2 then
    begin
      GotoXY(1, 1);
      for Row := 2 to ScrollRows do InsLine;
      SavedY := SavedY + ScrollRows - 1;
    end;
  end;
  SetCursor(True);
  if ReadSystemSettings then
  begin
    SystemSettings.CurWindow := WindowType;
    WriteSystemSettings;
  end;
  if SystemSettings.CurWindow <> 0 then cwindowon := True;
  GotoXY(SavedX, SavedY);
  TextAttr := SavedAttr;
  if SystemSettings.CurWindow = 1 then topscr;
end;

{ Set status window and update SystemSettings.WindowOn. }
procedure SetStatusWindow(Show: Boolean; WindowType: Integer);
begin
  if Show then
  begin
    if ReadSystemSettings then
    begin
      SystemSettings.WindowOn := True;
      if (SystemSettings.CurWindow < 1) or (SystemSettings.CurWindow > 7) then
        SystemSettings.CurWindow := 1;
      WriteSystemSettings;
    end;
    if WindowType = 0 then WindowType := SystemSettings.CurWindow;
    schangewindow(True, WindowType);
  end
  else
  begin
    sclearwindow;
    if ReadSystemSettings then
    begin
      SystemSettings.WindowOn := False;
      WriteSystemSettings;
    end;
  end;
end;

{ Restore console color and update SavedAttr. }
procedure RestoreConsoleColor;
var
  SavedAttr: Byte;  { Text attributes to restore }
  SavedRemoteOutput: Boolean;  { Saved remote output flag for RestoreConsoleColor }
begin
  if okansi then
  begin
    SavedAttr := curco;
    SavedRemoteOutput := outcom;
    outcom := False;
    setc(SavedAttr);
    outcom := SavedRemoteOutput;
  end;
end;

{ Use Str for ratiostr. }
function ratiostr(First, Second: LongInt): String;
var
  UnusedLocal: LongInt; { original stack slot }
  S: String;
begin
  if Second = 0 then S := cstrl(First) + ':0'
  else if First = 0 then S := '0:' + cstrl(Second)
  else
  begin
    Str(Second / First:1:1, S);
    S := '1:' + S;
  end;
  ratiostr := S;
end;

{ Update SystemSettings.CurWindow and SavedX during topscr. }
procedure topscr;
var
  History: array[1..2] of HistoryRec;  { Working array[1..2] of HistoryRec record }
  ReservedText1, ReservedText2: String; { original stack slots }
  Row, ReservedIndex1, ReservedIndex2: Integer;  { Row, reserved index1 and reserved index2 for topscr }
  SavedX, SavedY, SavedAttr, ReservedByte, Height: Byte;  { Saved x, saved y, saved attribute, reserved byte and height for topscr }
begin
  if (CurrentUserNum = -1) or (not cwindowon) or (not useron) then Exit;
  if (SystemSettings.CurWindow < 1) or (SystemSettings.CurWindow > 7) then
    SystemSettings.CurWindow := 1;

  SetCursor(False);
  SavedX := WhereX;
  SavedY := WhereY;
  SavedAttr := TextAttr;
  Height := getwindysize(SystemSettings.CurWindow);
  if SystemSettings.IsTopWindow and (Hi(WindMax) - Hi(WindMin) + 1 = ScreenRows) then
    SavedY := SavedY - Height;
  SetWindow(1, 1, 80, ScreenRows);
  TextBackground(0);
  if SystemSettings.IsTopWindow then
    SetWindow(1, 1, 80, getwindysize(SystemSettings.CurWindow))
  else
    SetWindow(1, ScreenRows + 1 - Height, 80, ScreenRows);
  for Row := 1 to Height do
  begin
    GotoXY(1, Row);
    ClrEol;
  end;

  if SystemSettings.IsTopWindow then GotoXY(1, Height)
  else GotoXY(1, 1);
  lcolor(25);
  ClrEol;
  TextBackground(0);
  if SystemSettings.IsTopWindow then SetWindow(1, 1, 80, Height - 1)
  else SetWindow(1, ScreenRows + 2 - Height, 80, ScreenRows);

  with ThisUser do
    case topwin of
      1:
        begin
          WriteWindowTextAt(1, 1,
            #3#11 + mln(Name, 30) + #3#7 + 'Sec: ' + #3#11 +
            mn(SL, 3) + #3#12 + aonoff(TemporarySysOp, '{+}', '   ') +
            #3#7 + ' Restr: '#3#11 + acflags(AC));
          WriteWindowTextAt(1, 2,
            #3#11 + mln(RealName, 30) + #3#7 + 'Fl1: ' + #3#11 +
            arflags(AFlags1) + '  ' + #3#9 +
            aonoff(spd = 'KB', '[local]', '[' + spd + ']'));
          WriteWindowTextAt(1, 3,
            #3#7'User-ID: '#3#14 + cstr(UserID) + '              ' +
            #3#7'Fl2: ' + #3#11 + arflags(AFlags2) + '  ' + #3#9 +
            aonoff(TransferRateBoost, '[arq]', ''));
        end;
      2:
        begin
          WriteWindowTextAt(1, 1,
            #3#11 + mln(Street, 30) + #3#7 + ' H: ' + #3#14 +
            mln(VoicePh, 20) + #3#7 + ' LO: ' + #3#14 +
            FormatTimeStamp('%m/%d/%Y', LastDate));
          WriteWindowTextAt(1, 2,
            #3#11 + mln(Location, 30) + #3#7 + ' B: ' + #3#14 +
            mln(DataPh, 20) + '     ' + #3#14 +
            FormatTimeStamp('%h:%n', LastDate) + ' (' + cstrl(TodayCalls) + ')');
          WriteWindowTextAt(1, 3,
            #3#11 + mln(PostalCode, 21) + #3#7 + ' Gender/DOB: ' + #3#14 +
            Gender + ' ' + mln(BirthDate, 8) +
            aonoff(BirthDate = '00/00/00', '     ',
              mln('(' + cstrl(ageuser(BirthDate)) + ')', 5)) +
            #3#7 + '      FO: ' + #3#14 + FirstDate);
        end;
      3:
        begin
          WriteWindowTextAt(1, 1,
            #3#7'Public:  '#3#14 + mn(PubPost, 5) +
            #3#7'  Calls: ' + #3#14 + mn(TotalCalls, 10) +
            #3#7 + '   Time: ' + #3#14 + mn(TotalTime, 6) +
            #3#7 + '  Expiry: ' + #3#14 +
            aonoff(ExpireDate <> '',
              aonoff(ExpireTo = '!', 'Delete', 'Level ' + ExpireTo), 'N/A'));
          WriteWindowTextAt(1, 2,
            #3#7'Private: '#3#14 + mn(PrivPost, 5) +
            #3#7'    PCR: ' + #3#14 +
            mln(aonoff(FNoPostRatio in AC, 'Exempt',
              '1:' + cstrl(Config.PostRatio[SL])), 10) +
            #3#7'   Bank: ' + #3#14 +
            mln(cstrl(TimeBank) + ' (' + cstrl(TBToday) + ')', 9) +
            #3#7 + ' Date: ' + #3#14 + aonoff(ExpireDate <> '', ExpireDate, 'Never'));
          WriteWindowTextAt(1, 3,
            #3#7'Netmail: '#3#14 + mn(NetPost, 5) +
            #3#7'  Ratio: ' + #3#14 +
            mln(ratiostr(PubPost, TotalCalls) +
              aonoff(postratiook(ThisUser), '', '(-)'), 10) +
            #3#7'   Language: ' + #3#14 + Language + ' (' + CurLanguage.FileName + ')');
        end;
      4:
        begin
          WriteWindowTextAt(1, 1,
            #3#7'UL#-K: '#3#14 +
            mln(cstrl(Uploads) + '-' + cstrl(UK) + 'k', 13) +
            #3#7 + '  Ratio: ' + #3#14 +
            mln(aonoff(FNoDLRatio in AC, 'Exempt',
              '1:' + cstrl(Config.DLRatio[SL])), 8) +
            #3#7 + '  UL/DL: ' + #3#14 +
            mln(ratiostr(Uploads, Downloads) +
              aonoff(dlratiook(ThisUser), '', '(-)'), 7) +
            #3#7'  Points: ' + #3#14 + mn(FilePoints, 5));
          WriteWindowTextAt(1, 2,
            #3#7'DL#-K: '#3#14 +
            mln(cstrl(Downloads) + '-' + cstrl(DK) + 'k', 13) +
            #3#7 + '    (K): ' + #3#14 +
            mln(aonoff(FNoDLRatio in AC, 'Exempt',
              '1:' + cstrl(Config.DLKRatio[SL])), 8) +
            #3#7 + '    (K): ' + #3#14 + ratiostr(UK, DK) + 'k' +
            aonoff(dlkratiook(ThisUser), '', '(-)'));
          LoadProtocol(DefProtocol);
          WriteWindowTextAt(1, 3,
            #3#7'Today: '#3#14 +
            mln(cstrl(TodayDL) + '-' + cstrl(TodayDK) + 'k', 13) +
            #3#7 + '  Daily: ' + #3#14 +
            mln(aonoff(FNoDailyRatio in AC, 'Exempt',
              cstrl(Config.DailyRatio[SL]) + '-' + cstrl(Config.DailyKRatio[SL]) + 'k'), 8) +
            #3#7'  Protocol: ' + #3#14 + '(' + DefProtocol + ')' +
            aonoff(DefProtocol in ['A'..'Z'], stripcolor(Protocol.Desc), 'None'));
        end;
      5:
        begin
          WriteWindowTextAt(1, 1, #3#7'  Date   Mins Call Usage New Publ Priv Net  Errs UL#-K      DL#-K');
          for Row := 1 to 2 do
          begin
            ReadHistoryEntry(History[Row], Row - 1);
            WriteWindowTextAt(1, Row + 1,
              aonoff(Row = 1, #3#11, #3#9) + History[Row].Date + #3#14 +
              mnr(History[Row].Active, 5) + mnr(History[Row].Calls, 5) +
              percent(History[Row].Active, 1440) + mnr(History[Row].NewUsers, 4) +
              mnr(History[Row].PubPost, 5) + mnr(History[Row].PrivPost, 5) +
              mnr(History[Row].NetPost, 4) + mnr(History[Row].CritErr, 6) + ' ' +
              mln(cstrl(History[Row].Uploads) + '-' + cstrl(History[Row].UK) + 'K', 11) +
              mln(cstrl(History[Row].Downloads) + '-' + cstrl(History[Row].DK) + 'K', 11));
          end;
        end;
      6:
        begin
          WriteWindowTextAt(1, 1, #3#11'A'#3#7' Alert Sound  '#3#11'D'#3#7' Local Display  ' +
            #3#11'G'#3#7' Page User    '#3#11'J'#3#7' DOS Shell    '#3#14'More keys are');
          WriteWindowTextAt(1, 2, #3#11'B'#3#7' Logoff Beep  '#3#11'E'#3#7' Edit User      ' +
            #3#11'H'#3#7' Hangup User  '#3#11'K'#3#7' Keyboard     '#3#14'available . . .');
          WriteWindowTextAt(1, 3, #3#11'C'#3#7' Chat w/User  '#3#11'F'#3#7' Log Toggles    ' +
            #3#11'I'#3#7' IgnoreConf   '#3#11'L'#3#7' ClearScreen  '#3#14'(hit right arrow)');
        end;
      7:
        begin
          WriteWindowTextAt(1, 1, #3#11'M'#3#7' Display File   '#3#11'Q'#3#7' Logoff Quit    ' +
            #3#11'T'#3#7' Top Window     '#3#11'W'#3#7' Window Toggle  '#3#11#30#31#3#7' +/- 1min');
          WriteWindowTextAt(1, 2, #3#11'O'#3#7' Remote Toggle  '#3#11'R'#3#7' Redraw Window  ' +
            #3#11'U'#3#7' Edit User      '#3#11'X'#3#7' Error Exit     '#3#11'pg'#30#31#3#7' +/- 5');
          WriteWindowTextAt(1, 3, #3#11'P'#3#7' Capture Screen '#3#11'S'#3#7' SysOp Access   ' +
            #3#11'V'#3#7' Validate User '#3#11#17#16#3#7' Window Type');
        end;
    end;

  if ChatReasonText <> '' then commandline(' Chat: ' + ChatReasonText)
  else if (topwin = 6) or (topwin = 7) then
    commandline(' SysOp Key Combination Help - ALT+@ (except for arrow keys)')
  else
    commandline('                                                                ALT-Z for Help');
  TextBackground(0);
  RestoreUserWindow;
  GotoXY(SavedX, SavedY);
  TextAttr := SavedAttr;
  RestoreConsoleColor;
  tleft;
  SetCursor(True);
end;

{ Update Bottom during GotoWindowRow. }
procedure GotoWindowRow(Column, FromBottom: Integer);
var
  Bottom: Integer;  { Bottom from getwindysize }
begin
  if SystemSettings.IsTopWindow then
    Bottom := getwindysize(SystemSettings.CurWindow) - 1
  else
    Bottom := ScreenRows;
  if SystemSettings.CurWindow = 2 then Dec(Bottom, 5);
  GotoXY(Column, Bottom - FromBottom);
end;

{ Return the remaining session time. }
procedure tleft;
var
  UnusedLocals: array[1..24] of Byte; { original stack slots }
  SavedX, SavedY, SavedAttr: Byte;  { Saved x, saved y and saved attribute for tleft }
begin
  if ((CurrentUserNum > -1) and cwindowon and useron) and (topwin <> 6) and (topwin <> 7) then
  begin
    SetCursor(False);
    SavedX := WhereX;
    SavedY := WhereY;
    SavedAttr := TextAttr;
    SetWindow(1, 1, 80, ScreenRows);
    if topwin = 1 then
    begin
      GotoWindowRow(19, 0);
      WriteWindowText(#3#9'(' + zeropad(StackK, 2) + ',' +
        zeropad(MemAvailK, 2) + 'KB) ');
    end;
    GotoWindowRow(72, 0);
    ClrEol;
    WriteWindowText(#3#7 + mln('TL=' + cstrl(nsl div 60), 8));
    GotoWindowRow(72, 1);
    ClrEol;
    WriteWindowText(#3#7 + mln('TO=' + cstrl((ltime - timeon) div 60), 8));
    GotoWindowRow(72, 2);
    ClrEol;
    if HangUp then WriteWindowText(#3#21#196#3#29'DROP'#3#21#196)
    else if doneafternext then WriteWindowText(#3#20#205#3#30'DNXT'#3#20#205)
    else if beepend then WriteWindowText(#3#20'<'#3#28'('#3#14'**'#3#28')'#3#20'>')
    else if trapping then WriteWindowText(#3#20#196#3#30'TRAP'#3#20#196)
    else if Alert in ThisUser.Status then WriteWindowText(#3#20#196#3#30'ALRT'#3#20#196)
    else if ChatReasonText <> '' then WriteWindowText(#3#25#196#3#27'CHAT'#3#25#196);
    RestoreUserWindow;
    GotoXY(SavedX, SavedY);
    TextAttr := SavedAttr;
    SetCursor(True);
  end;
  if (choptime <> 0) and (nsl < 0) then
  begin
    syslog('++ Logged user off in preparation for system event');
    lprintn($141);
    HangUp := True;
  end;
  if (choptime = 0) and (((not inchat) and (not inbank) and (nsl < 0)) and useron) then
  begin
    lprintn($142);
    if Config.TimeLeftBank and (ThisUser.TimeBank > 0) then
    begin
      inbank := True;
      sl1('Time expired');
      tbwithdraw;
      inbank := False;
    end;
    if nsl < 0 then HangUp := True;
  end;
  checkhangup;
end;

end.
