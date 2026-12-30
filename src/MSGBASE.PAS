unit MsgBase;

{ Shared message base operations for JAM and Squish. }
{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure defaultscan;
procedure scaninput(var S: String; Allowed: String; AllowEnter, AllowDigits: Boolean; MaxDigits: Integer);
procedure initbrd(Area: LongInt);
procedure MsgMove(Path, FileName: String);
procedure MsgRename(Path, FileName: String);
function fromyou: Boolean;
function isnew(Msg: LongInt): Boolean;
procedure readinzscan;
function subjmatch: Boolean;
function msgmatch: Boolean;
function toyou: Boolean;
procedure savezscanr;
procedure loadmhead(Msg: LongInt);
procedure loadmhead1(Msg: LongInt);
procedure newmix(Msg: LongInt; var ResultNum: LongInt);
procedure linkreply(Msg, Parent: LongInt);
procedure savemhead(Msg: LongInt);
procedure savemhead1(Msg: LongInt);
procedure unpostcredit(UserNum: Integer);
procedure msgpointdate(Date: LongInt; NetScan, AllAreas: Boolean);
procedure resetpointers;
procedure mbaselist(ForSysop, WithStatus: Boolean);
procedure MsgGetRange;
procedure MsgErase;
procedure MsgMaxMsgs(var First, Last: LongInt);
function countmsgs(Msg, JamLow, JamHigh, SquishLow, SquishHigh: LongInt; B: Boolean): LongInt;

implementation

uses
  CUser, NODELIST, Jam, Squish, MsgCtrl;

procedure defaultscan;
begin
  case CurrentMsgArea.ScanType of
    0, 2:
      begin
        MsgScanFlags.ReadNew := True;
        MsgScanFlags.ReadAll := True;
      end;
    1:
      begin
        MsgScanFlags.ReadNew := False;
        MsgScanFlags.ReadAll := False;
      end;
  end;
end;

procedure MsgMaxMsgs(var First, Last: LongInt);
begin
  if CurrentMsgArea.MBFormat = 2 then SquishMaxMsgs(First, Last);
end;

procedure MsgRename(Path, FileName: String);
begin
  case CurrentMsgArea.MBFormat of
    1: JamRename(Path, FileName);
    2: SquishRename(Path, FileName);
  end;
end;

procedure MsgMove(Path, FileName: String);
begin
  case CurrentMsgArea.MBFormat of
    1: JamMove(Path, FileName);
    2: SquishMove(Path, FileName);
  end;
end;

procedure MsgErase;
begin
  case CurrentMsgArea.MBFormat of
    1: JamErase;
    2: SquishErase;
  end;
  kill(CurrentMsgArea.MsgPath + CurrentMsgArea.FileName + '.MSI');
end;

procedure MsgGetRange;
begin
  case CurrentMsgArea.MBFormat of
    1: JamGetRange;
    2: SquishGetRange;
  end;
  if lomsg > himsg then lomsg := himsg;
end;

procedure initbrd(Area: LongInt);
begin
  if board <> Area then loadboard(Area);
  if readboard <> Area then
  begin
    case CurrentMsgArea.MBFormat of
      1: JamOpen(CurrentMsgArea.FileName);
      2: SquishOpen(CurrentMsgArea.FileName);
    end;
    if ThisUser.UserID > 0 then readinzscan;
    MsgGetRange;
    readboard := Area;
  end;
end;

procedure readinzscan;
var
  N: LongInt;
begin
  OpenFile(MsgScanFile, $42, SizeOf(MsgScanFlags));
  defaultscan;
  {$I+}
  N := FileSize(MsgScanFile);
  Seek(MsgScanFile, N);
  while (ThisUser.UserID - 1) >= N do
  begin
    Write(MsgScanFile, MsgScanFlags);
    Inc(N);
  end;
  Seek(MsgScanFile, ThisUser.UserID - 1);
  Read(MsgScanFile, MsgScanFlags);
  Close(MsgScanFile);
  {$I-}
  case CurrentMsgArea.MBFormat of
    2: SquishFindLastRead;
    1: JamFindLastRead;
  end;
end;

procedure savezscanr;
begin
  OpenFile(MsgScanFile, $41, SizeOf(MsgScanFlags));
  {$I+}
  Seek(MsgScanFile, ThisUser.UserID - 1);
  Write(MsgScanFile, MsgScanFlags);
  Close(MsgScanFile);
  {$I-}
  case CurrentMsgArea.MBFormat of
    2: SquishUpdateLastRead;
    1: JamUpdateLastRead;
  end;
end;

procedure loadmhead(Msg: LongInt);
begin
  case CurrentMsgArea.MBFormat of
    1: JamReadHeader(Msg);
    2: SquishReadHeader(Msg);
  end;
end;

procedure savemhead(Msg: LongInt);
begin
  case CurrentMsgArea.MBFormat of
    1: JamRewriteHeader(Msg);
    2: SquishUpdateMessage(Msg);
  end;
end;

procedure savemhead1(Msg: LongInt);
begin
  case CurrentMsgArea.MBFormat of
    1: JamUpdateMessage(Msg);
    2: SquishUpdateMessage(Msg);
  end;
end;

procedure loadmhead1(Msg: LongInt);
begin
  case CurrentMsgArea.MBFormat of
    1: JamReadMessage(Msg);
    2: SquishReadMessage(Msg);
  end;
end;

procedure newmix(Msg: LongInt; var ResultNum: LongInt);
begin
  case CurrentMsgArea.MBFormat of
    2: SquishAddMessage(ResultNum);
    1: JamAddMessage(Msg, ResultNum);
  end;
end;

procedure linkreply(Msg, Parent: LongInt);
begin
  case CurrentMsgArea.MBFormat of
    1: JamLinkReply(Msg, Parent);
    2: SquishLinkReply(Msg, Parent);
  end;
end;

function isnew(Msg: LongInt): Boolean;
begin
  isnew := Msg > mlastread;
end;

function subjmatch: Boolean;
begin
  subjmatch := Pos(searchkey, allcaps(getsubfield(6, PJamBuffer(mheader)))) > 0;
end;

function msgmatch: Boolean;
begin
  if Pos(searchkey, allcaps(getsubfield(6, PJamBuffer(mheader)))) > 0 then
    msgmatch := True
  else msgmatch := bmsearch(searchkey, 0, msglen) > 0;
end;

function fromyou: Boolean;
var
  Sender, RealNameLine: String;
begin
  Sender := allcaps(getsubfield(2, PJamBuffer(mheader)));
  RealNameLine := allcaps(getkludge(2000, 'REALNAME: ', PJamBuffer(mheader)));
  if mbrealname in CurrentMsgArea.MStatus then
    fromyou := (allcaps(ThisUser.RealName) = Sender) or
      ('REALNAME: ' + allcaps(ThisUser.RealName) = RealNameLine)
  else
    fromyou := (allcaps(ThisUser.Name) = Sender) or
      ('REALNAME: ' + allcaps(ThisUser.Name) = RealNameLine);
end;

function toyou: Boolean;
var
  S: String;
begin
  S := allcaps(getsubfield(3, PJamBuffer(mheader)));
  toyou := (allcaps(ThisUser.RealName) = S) or
    (allcaps(ThisUser.Name) = S);
end;

procedure scaninput(var S: String; Allowed: String; AllowEnter, AllowDigits: Boolean; MaxDigits: Integer);
var
  Previous: String[5];
  I: Integer;
  Ch: Char;
  Done: Boolean;
begin
  Done := False;
  S := '';
  repeat
    getkey(Ch);
    Ch := UpCase(Ch);
    Previous := S;
    if (S = '') and (Pos(Ch, Allowed) <> 0) then
    begin
      Done := True;
      S := Ch;
    end
    else if AllowDigits and (Pos(Ch, '0123456789') <> 0) then
    begin
      if Length(S) < MaxDigits then S := S + Ch;
    end
    else if (S <> '') and (Ch = #8) then Dec(S[0])
    else if Ch = #24 then
    begin
      for I := 1 to Length(S) do sprompt(#8' '#8);
      S := '';
      Previous := '';
    end
    else if (Ch = #13) and (AllowEnter or AllowDigits) then Done := True;
    if Length(S) < Length(Previous) then sprompt(#8' '#8);
    if Length(S) > Length(Previous) then sprompt(Copy(S, Length(S), 1));
  until Done or HangUp;
  if HangUp then S := ' ';
  nl;
end;

procedure mbaselist(ForSysop, WithStatus: Boolean);
var
  ReservedA, ReservedB: String; { Original frame slots. }
  OldArea, Area, Printed: Integer;
  SavedPause: Byte;
  Allowed, HeadingShown: Boolean;

  procedure Heading(Wide, WithStatus: Boolean);
  var
    FirstLine, SecondLine: String[50];
  begin
    FirstLine := aonoff(WithStatus, LangStr($3F0), LangStr($3E8));
    SecondLine := aonoff(WithStatus, LangStr($3F1), LangStr($3E9));
    if not Wide then
    begin
      lprint(FirstLine);
      lprint(SecondLine);
    end
    else
    begin
      lprint(FirstLine + ' ' + FirstLine);
      lprint(SecondLine + ' ' + SecondLine);
    end;
  end;

begin
  OldArea := board;
  lil := 0;
  Area := 0;
  Printed := 0;
  HeadingShown := False;
  SavedPause := pausemode;
  pausemode := 3;
  abort := False;
  nl;
  clearparams;
  while (Area < numboards) and (not abort) do
  begin
    loadboard(Area);
    Allowed := mbaseac(Area);
    if Allowed or (mbvisible in CurrentMsgArea.MStatus) then
    begin
      if Allowed and WithStatus then initbrd(Area);
      if not HeadingShown then
      begin
        if ThisUser.LineLen < 80 then Heading(False, WithStatus)
        else Heading(True, WithStatus);
        HeadingShown := True;
      end;
      if not Allowed then
      begin
        setparam(1, '');
        setparam(2, LangStr($3E7));
      end
      else
      begin
        setparam(1, cstrl(cmbase(True, Area)));
        if CurrentMsgArea.ScanType = 2 then setparam(2, LangStr($3E2))
        else if ForSysop then
          if aacs(CurrentMsgArea.NetACS) then
            if MsgScanFlags.ReadAll then setparam(2, LangStr($3E4))
            else setparam(2, LangStr($3E3))
          else
            if MsgScanFlags.ReadAll then setparam(2, LangStr($3E6))
            else setparam(2, LangStr($3E5))
        else if MsgScanFlags.ReadNew then setparam(2, LangStr($3E6))
        else setparam(2, LangStr($3E5));
      end;
      if not WithStatus then setparam(2, '');
      if WithStatus then lpromptn($3F2)
      else lpromptn($3EA);
      if ThisUser.LineLen < 80 then nl
      else if Odd(Printed) then nl
      else sprompt(' ');
      wkey;
      Inc(Printed);
    end;
    Inc(Area);
  end;
  if Printed = 0 then lprintn($3EB)
  else if not abort then
    if Odd(Printed) then nl;
  pausemode := SavedPause;
  loadboard(OldArea);
end;

procedure unpostcredit(UserNum: Integer);
var
  U: UserRec;
  Scratch: String; { Original frame slot. }
  Update: Boolean;
begin
  if UserNum = CurrentUserNum then U := ThisUser
  else
  begin
    OpenFile(UserFile, $40, SizeOf(UserRec));
    {$I+}
    Seek(UserFile, UserNum);
    Read(UserFile, U);
    Close(UserFile);
    {$I-}
  end;
  clearparams;
  setparam(1, aonoff(mbrealname in CurrentMsgArea.MStatus, U.RealName, U.Name));
  if aacs(CurrentMsgArea.SysOpACS) then Update := pynq(LangStr($3FC), False)
  else Update := True;
  if Update then
  begin
    case CurrentMsgArea.mbtype of
      1, 3:
        if CurrentMsgArea.MBPost = 2 then
        begin
          if U.PrivPost > 0 then Dec(U.PrivPost);
        end
        else if U.PubPost > 0 then Dec(U.PubPost);
      2: if U.NetPost > 0 then Dec(U.NetPost);
    end;
    if UserNum = CurrentUserNum then ThisUser := U
    else
    begin
      OpenFile(UserFile, $41, SizeOf(UserRec));
      {$I+}
      Seek(UserFile, UserNum);
      Write(UserFile, U);
      Close(UserFile);
      {$I-}
    end;
  end;
end;

procedure msgpointdate(Date: LongInt; NetScan, AllAreas: Boolean);
var
  Area, OldArea: Integer;

  procedure SetPointer(N: Integer);
  var
    Msg, Found: Integer;
  begin
    initbrd(N);
    sprompt(#8#8#8#8 + mnr(Round(N / (numboards - 1) * 100), 3) + '%');
    if N = board then
      if (NetScan and MsgScanFlags.ReadAll) or (MsgScanFlags.ReadNew and not NetScan) then
        if aacs(CurrentMsgArea.ReadACS) then
        begin
          Msg := himsg;
          Found := 0;
          repeat
            loadmhead(Msg);
            if mheader^.Date < Date then Found := 1;
            Dec(Msg);
          until (Msg <= lomsg) or (Found = 1);
          mlastread := Msg;
          savezscanr;
        end;
  end;

begin
  lprompt(LangStr($5CB) + '  0%');
  OldArea := board;
  if not AllAreas then SetPointer(board)
  else for Area := 0 to numboards-1 do SetPointer(Area);
  lprint(#8#8#8#8 + LangStr($10));
  initbrd(OldArea);
end;

procedure resetpointers;
var
  Area: Integer;
  Reserved: array[1..4] of Byte;
  OldArea: Integer;
begin
  lprompt(LangStr($5CB) + '  0%');
  OldArea := board;
  readboard := -1;
  for Area := 0 to numboards - 1 do
  begin
    initbrd(Area);
    sprompt(#8#8#8#8 + mnr(Round(Area / (numboards - 1) * 100), 3) + '%');
    if Area = board then
    begin
      OpenFile(MsgScanFile, $41, SizeOf(MsgScanFlags));
      {$I+}
      Seek(MsgScanFile, ThisUser.UserID - 1);
      defaultscan;
      Write(MsgScanFile, MsgScanFlags);
      Close(MsgScanFile);
      {$I-}
      mlastread := 0;
      if CurrentMsgArea.MBFormat = 2 then SquishUpdateLastRead;
    end;
  end;
  lprint(#8#8#8#8 + LangStr($10));
  initbrd(OldArea);
end;

function countmsgs(Msg, JamLow, JamHigh, SquishLow, SquishHigh: LongInt; B: Boolean): LongInt;
begin
  if (mbinternet in CurrentMsgArea.MStatus) and (CurrentMsgArea.mbtype = 3) then countmsgs := 0
  else case CurrentMsgArea.MBFormat of
    1: countmsgs := JamCountMessages(JamLow, JamHigh, Msg, B);
    2: countmsgs := SquishCountMessages(SquishLow, SquishHigh, Msg, B);
  end;
end;

end.
