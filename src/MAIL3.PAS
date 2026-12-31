unit MAIL3;

{ Message navigation, posting, attachment handling and extraction. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, MsgCtrl;

var
  showmsg: Boolean;  { Showmsg flag }

procedure readmsg(var Done: Boolean; L: LongInt; B: Byte); { $2370 }
function okpost(B: Boolean): Boolean; { $0D9B }
procedure logpost(B: Boolean); { $0F2E }

procedure browsetitles(var MsgNum: LongInt; A, B: Boolean);

procedure ExtractMsgToFile(var Done: Boolean; Mode: Word);
procedure splitpath(var Name, Directories: String);
procedure killattach(Header: PJamBuffer; MsgNum: Integer);
procedure moveattach(Header: PJamBuffer; MsgNum: Integer);
procedure getattach(Header: PJamBuffer; MsgNum: Integer);
procedure notifyauthor(Action: String);
function okmsg(Mode: Byte): Boolean;
procedure prevmsg(var MsgNum: LongInt);
procedure nextmsg(var MsgNum: LongInt);
procedure nextmatch(var MsgNum: LongInt; Mode: Byte);
procedure prevmatch(var MsgNum: LongInt; Mode: Byte);

implementation

uses
  SYSOP3, MsgBase, MsgKludg, SysOp11, Logon2, Common3, FileCopy, File1,
  MailWrit, Email, MailRead, FileUtil;

{ Extract message to file using aonoff. }
procedure ExtractMsgToFile(var Done: Boolean; Mode: Word);
begin
  {$I+}
  if exphdr then
  begin
    WriteLn(expfile, ' * Message extracted by ' +
      aonoff(mbrealname in CurrentMsgArea.MStatus, ThisUser.RealName, ThisUser.Name) +
      ' via Telegard ' + BBSVersionText + RegistrationName);
    WriteLn(expfile, ' * Message extracted ' + etime(ltime));
    WriteLn(expfile, '       Message to : ' + msgto(mheader, CurrentMsgArea.mbtype = 2));
    WriteLn(expfile, '             From : ' + msgfrom(mheader, CurrentMsgArea.mbtype = 2));
    WriteLn(expfile, '          Subject : ' + msgsubj(mheader));
    WriteLn(expfile, '        Date/Time : ' + msgdate(mheader));
    WriteLn(expfile);
  end;
  WriteLn(expfile, '----------------- b e g i n  e x t r a c t e d  m e s s a g e ----------------' + '');
  {$I-}
  { The original export caller passes the whole mode word in the reserved slot. }
  asm
    push word ptr mheader + 2
    push word ptr mheader
    push Mode
    mov al, 1
    push ax
    mov al, 0
    push ax
    mov al, 0
    push ax
    call outmessagetext
    les di, Done
    mov es:[di], al
  end;
end;

{ Update Directories during splitpath. }
procedure splitpath(var Name, Directories: String);
begin
  Directories := '';
  while Pos('\', Name) > 0 do
  begin
    Directories := Directories + Copy(Name, 1, Pos('\', Name));
    Delete(Name, 1, Pos('\', Name));
  end;
  if Directories = '' then Directories := Config.AttachPath;
end;

{ Update Deleted and Field during killattach. }
procedure killattach(Header: PJamBuffer; MsgNum: Integer);
var
  Name, Directories: astr;  { Name and directories for killattach }
  Reserved: array[1..254] of Byte;  { Reserved storage }
  UnusedFlag, Deleted: Boolean;  { Reserved storage }
  Field: PJamSubfield;  { Field for killattach }
  ID, Unused, Index: Word;  { ID, unused and index for killattach }
begin
  Deleted := False;
  Index := 1;
  while (Index < Header^.Header.SubfieldLen) and (jkillfiles in Header^.Header.Attribute) do
  begin
    Field := @Header^.Subfields[Index];
    ID := Field^.FieldID;
    if (ID = 9) or (ID = 10) or (ID = 12) then
    begin
      Name[0] := Chr(Field^.DataLen);
      Move(Header^.Subfields[Index + 8], Name[1], Field^.DataLen);
      splitpath(Name, Directories);
      kill(Directories + Name);
    end;
    Inc(Index, Field^.DataLen + 8);
  end;
  Exclude(Header^.Header.Attribute, jfileattach);
  if MsgNum > -1 then savemhead(MsgNum);
end;

{ Move attach and update Destination. }
procedure moveattach(Header: PJamBuffer; MsgNum: Integer);
var
  Name, Path: String[101];  { Name and path for moveattach }
  Destination: String[41];  { Destination for moveattach }
  Field: PJamSubfield;  { Field for moveattach }
  ID, Index: Word;  { ID and index for moveattach }
  Moved, NoSpace, AllMoved: Boolean;  { Moved, no space and all moved flag for moveattach }
begin
  Destination := '';
  NodelistInputHelp := LangStr(1293);
  inputpath(LangStr(1292), Destination, 40, True);
  if Destination <> '' then
  begin
    Index := 1;
    AllMoved := True;
    while Index < Header^.Header.SubfieldLen do
    begin
      Field := @Header^.Subfields[Index];
      ID := Field^.FieldID;
      if ID = 9 then
      begin
        Name[0] := Chr(Field^.DataLen);
        Move(Header^.Subfields[Index + 8], Name[1], Field^.DataLen);
        splitpath(Name, Path);
        MoveFile(Moved, NoSpace, True, Path + Name, Destination + Name);
        AllMoved := AllMoved and Moved;
      end;
      Inc(Index, Field^.DataLen + 8);
    end;
    if AllMoved and toyou then killattach(Header, MsgNum);
  end;
end;

{ Retrieve attach and update Downloaded. }
procedure getattach(Header: PJamBuffer; MsgNum: Integer);
var
  Name, Path: String[101];  { Name and path for getattach }
  Selection: String[11];  { Selection for getattach }
  Field: PJamSubfield;  { Field for getattach }
  ID, Choice, Number, Index: Word;  { ID, choice, number and index for getattach }
  Attachment: file;  { File opened using Path }
  ByteCount: LongInt;  { Byte count from FileSize }
  Downloaded: Boolean;  { Downloaded flag for getattach }
begin
  Downloaded := False;
  repeat
    Selection := '';
    lprintn(1294);
    showattach(Header, True, -1);
    inputmain(LangStr(1287), Selection, ['0'..'9', LangChar(1288, 1)], 0, 10, 1, 4);
    { The original tests the attachment name here and the selection at loop exit. }
    if (Selection <> '') and (Pos(LangChar($508, 1), Name) = 0) then
    begin
      Number := 0;
      Choice := value(Selection);
      Index := 1;
      Downloaded := False;
      while (Index < Header^.Header.SubfieldLen) and not Downloaded do
      begin
        Field := @Header^.Subfields[Index];
        ID := Field^.FieldID;
        if ID = 9 then
        begin
          Inc(Number);
          if Number = Choice then
          begin
            Name[0] := Chr(Field^.DataLen);
            Move(Header^.Subfields[Index + 8], Name[1], Field^.DataLen);
            splitpath(Name, Path);
            Assign(Attachment, Path + Name);
            Reset(Attachment, 1);
            if IOResult = 0 then
            begin
              {$I+}
              ByteCount := FileSize(Attachment);
              Close(Attachment);
              {$I-}
              send1(Path, Name, ByteCount, 0, True, False, ThisUser.DefProtocol, Downloaded);
              Downloaded := True;
            end
            else lprintn(1290);
          end;
        end;
        Inc(Index, Field^.DataLen + 8);
      end;
      if (Choice <> 0) and (not Downloaded) then lprintn($50A);
    end;
  until HangUp or (Pos(LangChar($508, 1), Selection) <> 0);
  if Downloaded and toyou then
    if pynq(LangStr(1279), False) then killattach(Header, MsgNum);
end;

{ Update Browsing and abort during browsetitles. }
procedure browsetitles(var MsgNum: LongInt; A, B: Boolean);
var
  Reserved: array[1..514] of Byte;  { Reserved storage }
  LastShown, Lines: Integer;  { Last shown and lines for browsetitles }
  Deleted, PrivateMsg, ToUser, FromUser, Visible, Browsing: Boolean;  { Deleted through browsing flag for browsetitles }
begin
  Browsing := True;
  abort := False;
  lil := 0;
  Lines := 0;
  LastShown := -1;
  if (mbinternet in CurrentMsgArea.MStatus) and (CurrentMsgArea.mbtype = 3) then
  begin
    lprintn(1078);
    lprintn(1079);
  end
  else
  begin
    lprintn(1075);
    lprintn(1076);
  end;
  while (((not HangUp) and (not abort)) and (ThisUser.PageLen - 3 > lil)) and Browsing do
  begin
    if (MsgNum < lomsg) or (MsgNum > himsg) then Browsing := False;
    if Browsing then
    begin
      loadmhead(MsgNum);
      if curmsg <> -1 then
      begin
        Deleted := 31 in mheader^.Attr;
        PrivateMsg := not (fromyou or toyou) and
                      ((2 in mheader^.Attr) or (CurrentMsgArea.MBPost = 2));
        Visible := not (Deleted or PrivateMsg);
        ToUser := toyou;
        FromUser := fromyou;
        if Visible or aacs(CurrentMsgArea.SysOpACS) then
        begin
          clearparams;
          setparam(1, '');
          if Deleted then setparam(1, LangStr(1081))
          else if toyou then
          begin
            if 3 in mheader^.Attr then setparam(1, LangStr($43A))
            else setparam(1, LangStr(1084));
          end
          else if fromyou then setparam(1, LangStr(1085))
          else if isnew(MsgNum) then setparam(1, LangStr(1083));
          setparam(2, cstrl(MsgNum));
          setparam(3, subjprefix(msgfrom(mheader, False), fromyou));
          setparam(4, subjprefix(msgto(mheader, False), toyou));
          setparam(5, msgsubj(mheader));
          setparam(6, msgdate(mheader));
          setparam(7, fromaddr(PJamBuffer(mheader)));
          setparam(8, toaddr(PJamBuffer(mheader)));
          if (mbinternet in CurrentMsgArea.MStatus) and (CurrentMsgArea.mbtype = 3) then lprintn($438)
          else lprintn(1077);
          LastShown := MsgNum;
        end;
        wkey;
      end;
      nextmatch(MsgNum, Byte(A));
      lastscan := LastShown;
    end;
  end;
  if Byte(A) <> 1 then Dec(MsgNum);
  if MsgNum < lomsg then MsgNum := lomsg;
  lastscan := LastShown;
  if B then MsgNum := LastShown;
end;

{ Checks posting access and optionally displays the first denial reason. }
{ Return Denied. }
function okpost(B: Boolean): Boolean;
var
  Denied: Boolean;  { Denied flag for okpost }

  { Update Denied for okpost. }
  procedure Deny(MessageID: Word);
  begin
    if (not Denied) and B then
      lprintn(MessageID);
    Denied := True;
  end;

begin
  Denied := False;
  if not aacs(CurrentMsgArea.PostACS) then Deny($514);
  if rpost in ThisUser.AC then Deny(1301);
  if CurrentMsgArea.mbtype = 2 then
  begin
    if (not aacs(Config.NormNetPost)) or (rpostnet in ThisUser.AC) then Deny($516);
    if (ThisUser.Debit >= ThisUser.Credit) and (not (mbnocredit in CurrentMsgArea.MStatus)) then Deny($517);
  end
  else if (CurrentMsgArea.mbtype <> 1) and (rpostecho in ThisUser.AC) then Deny($518);
  if CurrentMsgArea.MBPost <> 2 then
    if not aacs(Config.NormPubPost) then Deny($519);
  if CurrentMsgArea.MBPost = 2 then
    if (not aacs(Config.NormPrivPost)) or (rpostpvt in ThisUser.AC) then Deny($51A);
  okpost := Denied;
end;

{ Logs a posted message and updates the corresponding statistics. }
{ Update Subject during logpost. }
procedure logpost(B: Boolean);
var
  Subject: String;  { Subject from getsubfield }
begin
  Subject := getsubfield(6, PJamBuffer(msgptr));
  if Subject <> '' then
    syslog('+ "`0B' + Subject + '`07" posted on `0E' + CurrentMsgArea.Name + '`07')
  else
    syslog('+ Message posted on `0E' + CurrentMsgArea.Name + '`07');
  syslog('  To: `0A' + msgto(PJamBuffer(msgptr), CurrentMsgArea.mbtype = 2) + '`07');
  topscr;
  if B then lprintn(1310);
  if CurrentMsgArea.mbtype = 2 then
  begin
    if (not (mbnocredit in CurrentMsgArea.MStatus)) and chargenet then
      Inc(ThisUser.Debit, NodelistRecord.Cost);
    Inc(ThisUser.NetPost);
    inchistory(22, 1);
    if CurrentMsgArea.MBFormat = 2 then
      makesem('NETMAIL.TGS' + '')
    else
      makesem('NETMAIL.TGJ' + '');
  end
  else
  begin
    if CurrentMsgArea.mbtype <> 1 then
      if CurrentMsgArea.MBFormat = 2 then
        makesem('ECHOMAIL.TGS' + '')
      else
        makesem('ECHOMAIL.TGJ' + '');
    if jprivate in PJamBuffer(msgptr)^.Header.Attribute then
    begin
      Inc(ThisUser.PrivPost);
      inchistory(21, 1);
    end
    else
    begin
      if not (mbnopubstat in CurrentMsgArea.MStatus) then Inc(ThisUser.PubPost);
      inchistory(20, 1);
    end;
  end;
end;

{ Update Recipient during notifyauthor. }
procedure notifyauthor(Action: String);
var
  Recipient: String;  { Recipient from msgto }
begin
  Recipient := msgto(mheader, False);
  if Recipient <> '' then
  begin
    Recipient := Recipient + ' ' + Action + ' your message on ' + etime(ltime) + '.';
    sendmsguser(msgfrom(mheader, False), Recipient);
  end;
end;

{ Evaluate okmsg using Mode and fromyou. }
function okmsg(Mode: Byte): Boolean;
begin
  case Mode of
    5, 6, 0, 1, 7: okmsg := fromyou or toyou;
    4, 2: okmsg := toyou;
    3: okmsg := fromyou;
  end;
end;

{ Update showmsg during prevmsg. }
procedure prevmsg(var MsgNum: LongInt);
begin
  repeat
    Dec(MsgNum);
    loadmhead(MsgNum);
  until (MsgNum < lomsg) or (curmsg > -1);
  if (MsgNum >= lomsg) and (curmsg > -1) then showmsg := True;
end;

{ Update showmsg during nextmsg. }
procedure nextmsg(var MsgNum: LongInt);
begin
  repeat
    Inc(MsgNum);
    loadmhead(MsgNum);
  until (MsgNum > himsg) or (curmsg > -1);
  if MsgNum <= himsg then showmsg := True;
end;

{ Update MsgNum and showmsg during nextmatch. }
procedure nextmatch(var MsgNum: LongInt; Mode: Byte);
var
  Found: Integer;  { Indicates a matching entry }
begin
  case Mode of
    4, 2, 3, 5, 6:
      begin
        Found := himsg + 1;
        if MsgNum < himsg then
        begin
          repeat
            Inc(MsgNum);
            if Mode = 5 then loadmhead1(MsgNum)
            else loadmhead(MsgNum);
            if curmsg > -1 then
              if (((Mode = 6) and subjmatch) or ((Mode = 5) and msgmatch)) or
                 ((Mode <> 6) and (Mode <> 5) and (Mode <> 5) and okmsg(Mode)) then
                Found := MsgNum;
          until (MsgNum = himsg) or (Found <> himsg + 1);
        end;
        MsgNum := Found;
        if MsgNum <= himsg then showmsg := True;
      end;
    0, 7: nextmsg(MsgNum);
    1: prevmsg(MsgNum);
  end;
end;

{ Update MsgNum and showmsg during prevmatch. }
procedure prevmatch(var MsgNum: LongInt; Mode: Byte);
var
  Found: Integer;  { Indicates a matching entry }
begin
  case Mode of
    4, 2, 3, 5, 6:
      begin
        Found := -1;
        if MsgNum > lomsg then
        begin
          repeat
            Dec(MsgNum);
            if Mode = 5 then loadmhead1(MsgNum)
            else loadmhead(MsgNum);
            if curmsg > -1 then
              if (((Mode = 6) and subjmatch) or ((Mode = 5) and msgmatch)) or
                 ((Mode <> 6) and (Mode <> 5) and okmsg(Mode)) then
                Found := MsgNum;
          until (Found <> -1) or (MsgNum = lomsg);
        end;
        MsgNum := Found;
        if MsgNum > -1 then showmsg := True;
      end;
    0, 7: prevmsg(MsgNum);
    1: nextmsg(MsgNum);
  end;
end;

{ Read message and update LeaveReader. }
procedure readmsg(var Done: Boolean; L: LongInt; B: Byte); { $2370 }
var
  CloseBase, Displayed, AutoRead, LeaveReader, OfferPost, ReadNext,  { Close base, displayed, auto read, leave reader, offer post and read next for readmsg }
    Backward, PrivateArea, PersonalScan: Boolean;  { Backward, private area and personal scan flag for readmsg }
  WriteOK, SkipMessage, SavedLoadFlag: Boolean;  { Write ok, skip message and saved load flag flag for readmsg }
  Direction: ShortInt;  { Direction for readmsg }
  ReservedBeforeFile: Byte;  { Reserved storage }
  ExportFile: File;  { File opened using expname }
  SelectedNumber, AddressIndex: LongInt;  { Selected number and address index for readmsg }
  ReservedBeforeArea: LongInt;  { Reserved storage }
  AreaNumber: LongInt;  { Area number from FindAreaIdx }
  ReservedBeforeCommand: Byte;  { Reserved storage }
  CommandLine: String[80];  { Command line from LangStr }
  CommandKey: Char;  { Command key for readmsg }
  PendingCommand: Byte;  { Pending command for readmsg }

  { Evaluate MustDelete using aacs and CurrentMsgArea. }
  function MustDelete: Boolean;
  begin
    MustDelete := (not aacs(CurrentMsgArea.SysOpACS)) and
      (((board = 0) and (rmsg in ThisUser.AC)) or
       ((CurrentMsgArea.mbtype = 2) and (rnetmaildel in ThisUser.AC)));
  end;

  { Check CanLeaveMessage for the caller and update ReadNext. }
  function CanLeaveMessage: Boolean;
  begin
    CanLeaveMessage := True;
    if MustDelete then
      if toyou and (not (31 in mheader^.Attr)) then
      begin
        lprintn(1311);
        CanLeaveMessage := False;
        ReadNext := True;
        Direction := 0;
        LeaveReader := False;
        Done := False;
      end;
  end;

  { Set direction after delete and update ReadNext. }
  procedure SetDirectionAfterDelete;
  begin
    if CurrentMsgArea.MBFormat = 2 then
    begin
      ReadNext := False;
      if L > himsg then
      begin
        if B = 1 then Direction := 1
        else Direction := -1;
      end
      else
      begin
        Dec(L);
        if B = 1 then Direction := -1
        else Direction := 1;
      end;
    end;
  end;

  { Update OriginalArea and OriginalAreaName for readmsg. }
  procedure ForwardMessage(Action: Byte);
  var
    Area, OriginalArea: Integer;  { Area and original area for ForwardMessage }
    ReservedBeforeAnswer: LongInt;  { Reserved storage }
    Answer: String;  { Answer from msgsubj }
    NewMessage: LongInt;  { New message for ForwardMessage }
    Ok, ReservedAfterOK, Selected, ReservedAfterSelected: Boolean;  { Ok, reserved after ok, selected and reserved after selected flag for ForwardMessage }
    OriginalAreaName: String;  { Original area name for ForwardMessage }
  begin
    OriginalArea := board;
    OriginalAreaName := CurrentMsgArea.Name;
    if 31 in mheader^.Attr then
      lprintn(1319 + Action)
    else
    begin
      Selected := False;
      repeat
        Area := -1;
        Answer := '';
        inputmain(LangStr(1322 + Action), Answer,
          ['0'..'9', LangChar(1326, 1), LangChar(1326, 2)], 0, 3, 1, 0);
        if (Answer = LangChar($52E, 2)) or (Answer = '') then
          Selected := True
        else if Answer = LangChar(1326, 1) then
          mbaselist(False, False)
        else
        begin
          Area := cmbase(False, value(Answer));
          if (Area >= 0) and (Area < numboards) then
            if (Action = 3) or (Area <> board) then Selected := True;
          if not Selected then lprintn($52E + Action);
        end;
      until Selected or HangUp;
      if (Area >= 0) and (Area < numboards) then
      begin
        initbrd(Area);
        Ok := Area = board;
        if Ok then
        begin
          if Action = 3 then
          begin
            tostat := 10;
            substat := 8;
            edstat := 10;
            newmsg(False, Ok);
            inputto('' + '', '' + '', Ok);
            Answer := msgsubj(mheader);
            if Copy(Answer, Length(Answer) - 5, 6) <> ' (fwd)' then
              Answer := Answer + ' (fwd)';
            ptl(Answer, False, Ok);
            setfrom('' + '');
          end
          else
          begin
            PJamBuffer(msgptr)^ := PJamBuffer(mheader)^;
            if CurrentMsgArea.MBPost = 2 then Include(PMsgHdrRec(msgptr)^.Attr, 2);
            PMsgHdrRec(msgptr)^.Attr := PMsgHdrRec(msgptr)^.Attr - [23, 24, 25];
            case CurrentMsgArea.mbtype of
              2: Include(PMsgHdrRec(msgptr)^.Attr, 25);
              3: Include(PMsgHdrRec(msgptr)^.Attr, 24);
            else
              Include(PMsgHdrRec(msgptr)^.Attr, 23);
            end;
          end;
          if Ok then
          begin
            inserttext(1, '----------------- b e g i n  f o r w a r d e d  m e s s a g e ----------------'#13 + '');
            if pynq(LangStr(1330), True) then
            begin
              inserttext(1, #13 + '');
              if Action = 3 then
              begin
                inserttext(1, '        Date/Time : ' + msgdate(mheader) + #13);
                inserttext(1, '          Subject : ' + msgsubj(mheader) + #13);
                inserttext(1, '             From : ' + msgfrom(mheader, CurrentMsgArea.mbtype = 2) + #13);
                inserttext(1, '      Original to : ' + msgto(mheader, CurrentMsgArea.mbtype = 2) + #13);
              end;
              if OriginalArea <> board then
                inserttext(1, ' * Originally posted in area ' + OriginalAreaName + '`07'#13);
              inserttext(1, ' * Message forwarded by ' +
                aonoff(mbrealname in CurrentMsgArea.MStatus, ThisUser.RealName, ThisUser.Name) +
                ' via Telegard ' + BBSVersionText + RegistrationName + #13);
            end;
            if Action = 3 then
            begin
              stripkludges(False, 3, PJamBuffer(msgptr));
              addtext('------------------- e n d  f o r w a r d e d  m e s s a g e ------------------'#13 + '');
            end
            else stripkludges(True, 1, PJamBuffer(msgptr));
            saveit(Action = 3, False);
            if Ok then
            begin
              newmix(-1, NewMessage);
              clearparams;
              setparam(1, cstrl(NewMessage));
              lprintn(1236);
            end;
          end;
        end;
        if OriginalArea <> board then initbrd(OriginalArea)
        else MsgGetRange;
        ReadNext := True;
        Direction := 0;
        showmsg := True;
        if (Action = 1) and Ok then
        begin
          Include(mheader^.Attr, 31);
          savemhead1(L);
          SetDirectionAfterDelete;
        end;
      end;
      nl;
      fwdarea := -1;
      fwdnum := -1;
    end;
  end;

  { Mark received and update tostat. }
  procedure MarkReceived;
  type
    PReceiptHeader = ^TReceiptHeader;
    TReceiptHeader = record
      Prefix: array[0..39] of Byte;  { +0x00 Prefix entries in TReceiptHeader }
      Received: LongInt;  { Received in TReceiptHeader }
    end;
  var
    DateReceived: LongInt;  { Date received for MarkReceived }
    Ok: Boolean;
  begin
    if toyou and (not (3 in mheader^.Attr)) then
    begin
      Include(mheader^.Attr, 3);
      PReceiptHeader(mheader)^.Received := ltime;
      savemhead(L);
      if ((17 in mheader^.Attr) and Config.NetConfirm) and (CurrentMsgArea.mbtype = 2) then
      begin
        newmsg(False, Ok);
        tostat := 11;
        substat := 11;
        edstat := 9;
        inputto(msgfrom(mheader, False),
          fromaddr(PJamBuffer(mheader)), Ok);
        ptl('Return receipt confirmation' + '', False, Ok);
        setfrom('Telegard' + '');
        addtext('* Confirmation receipt:'#13 + '');
        addtext('      Message to : ' + msgto(mheader, True) + #13);
        addtext('            From : ' + msgfrom(mheader, True) + #13);
        addtext('         Subject : ' + msgsubj(mheader) + #13);
        addtext('       Date/Time : ' + msgdate(mheader) + #13);
        addtext('        Received : ' + etime(ltime) + #13);
        saveit(True, False);
        newmix(-1, DateReceived);
        MsgMaxMsgs(L, DateReceived);
      end;
    end;
  end;

begin
  LeaveReader := False;
  AutoRead := False;
  Direction := 0;
  Backward := False;
  Displayed := False;
  ReadNext := False;
  abort := False;
  PendingCommand := 0;
  OfferPost := False;
  PersonalScan := B in [2..4];
  PrivateArea := CurrentMsgArea.MBPost = 2;
  expname := CurrentMsgArea.FileName + '.TXT';
  CloseBase := False;
  showmsg := True;
  if L < lomsg then L := lomsg;
  if L > himsg then L := himsg;
  if (B = 6) or (B = 5) then
  begin
    L := L - 1;
    nextmatch(L, B);
    if L > himsg then
    begin
      lprintn(1312);
      LeaveReader := True;
    end;
  end;
  while (not LeaveReader) and (not HangUp) do
  begin
    if (L < lomsg) or (L > himsg) then
    begin
      OfferPost := (not PersonalScan) and (not okpost(False));
      LeaveReader := True;
    end
    else
    begin
      if PendingCommand <> 0 then
      begin
        case PendingCommand of
          1:
            begin
              if (L = himsg) and (L > lomsg) and (B <> 1) then Dec(L);
              browsetitles(L, Boolean(B), True);
              if (L = himsg) and (L > lomsg) then prevmsg(L);
            end;
          2: SelectedNumber := nummail;
        end;
        showmsg := True;
        ReadNext := True;
        nl;
        PendingCommand := 0;
      end;
      lastscan := L;
      if showmsg then loadmhead1(L);
      showmsg := False;
      SkipMessage := False;
      if not okmsg(B) then
        if PersonalScan then SkipMessage := True
        else if ((2 in mheader^.Attr) or PrivateArea) and
                (not aacs(CurrentMsgArea.SysOpACS)) then SkipMessage := True;
      if (31 in mheader^.Attr) and ((B = 2) or (B = 3)) then SkipMessage := True;
      if (31 in mheader^.Attr) and (not aacs(CurrentMsgArea.SysOpACS)) then
        SkipMessage := True;
      if curmsg = -1 then SkipMessage := True;
      if SkipMessage then
      begin
        if Backward then Direction := -1
        else Direction := 1;
        ReadNext := True;
      end;
      if not ReadNext then
      begin
        Backward := False;
        Direction := 0;
        SkipMessage := not AutoRead;
        asm
          push word ptr mheader + 2
          push word ptr mheader
          push word ptr L
          mov al, 0
          push ax
          test byte ptr ThisUser.Flags, 2
          mov al, 0
          je @@NoClear
          inc ax
        @@NoClear:
          and al, SkipMessage
          push ax
          test byte ptr ThisUser.Flags, 16
          mov al, 0
          je @@NoPause
          inc ax
        @@NoPause:
          and al, SkipMessage
          push ax
          call outmessagetext
          mov Displayed, al
        end;
        if Displayed then
          if (13 in mheader^.Attr) and ((not PrivateArea) or toyou) then
          begin
            if spd = 'KB' then
            begin
              if pynq(LangStr(1291), True) then moveattach(PJamBuffer(mheader), L);
            end
            else
              if pynq(LangStr(1289), True) then getattach(PJamBuffer(mheader), L);
            nl;
          end;
        MarkReceived;
        statline('' + '');
        if B = 7 then
          if isnew(L) then
          begin
            mlastread := L;
            CloseBase := True;
          end;
      end;
      if AutoRead then
        if abort or (L = himsg) then
        begin
          AutoRead := False;
          lprintn(1314);
        end;
      abort := False;
      ReadNext := False;
      if AutoRead or (Direction <> 0) then CommandLine := ''
      else
      begin
        CommandLine := LangStr(1252);
        if aacs(CurrentMsgArea.SysOpACS) then CommandLine := CommandLine + LangStr(1253);
        if cso then CommandLine := CommandLine + LangStr(1254);
        lil := 0;
        ReadNext := True;
        Direction := 0;
        if ltime - lastnodechk >= Config.NodeCheck then
          if checknodemsg(NodeNumber) then nl;
        lpromptn(1251);
        scaninput(CommandLine, CommandLine, True, True, 5);
      end;
      CommandKey := #0;
      if CommandLine = '' then
      begin
        if CanLeaveMessage then
        begin
          if Backward then Direction := -1
          else Direction := 1;
          ReadNext := False;
        end;
      end
      else if isdigit(CommandLine[1]) then
      begin
        SelectedNumber := value(CommandLine);
        if ((SelectedNumber >= lomsg) and (SelectedNumber <= himsg)) and CanLeaveMessage then
        begin
          loadmhead(SelectedNumber);
          if curmsg = -1 then SelectedNumber := -1
          else if (PersonalScan or (B = 6)) or (B = 5) then
            if (((B = 6) and (not subjmatch)) or ((B = 5) and (not msgmatch))) or
               (((B <> 6) and (B <> 5)) and (not okmsg(B))) then SelectedNumber := -1;
          if SelectedNumber <> -1 then
          begin
            L := SelectedNumber;
            ReadNext := False;
            showmsg := True;
          end
          else
          begin
            lprintn(1318);
            Direction := 0;
            ReadNext := True;
          end;
        end;
        if ReadNext then nl;
      end
      else CommandKey := CommandLine[1];

      { Command dispatch begins at $2B04. }
      if (LangChar($4E4, 1) = CommandKey) or
         (LangChar(1252, 6) = CommandKey) then
      begin
        if CanLeaveMessage then
          if MustDelete then
          begin
            Direction := 1;
            L := lomsg;
          end
          else
          begin
            if LangChar(1252, 1) = CommandKey then Done := True;
            LeaveReader := True;
            nl;
          end;
      end
      else if LangChar(1252, 2) = CommandKey then
      begin
        for SelectedNumber := 1255 to 1264 do lprintn(SelectedNumber);
        if aacs(CurrentMsgArea.SysOpACS) then
          for SelectedNumber := 1265 to 1266 do lprintn(SelectedNumber);
        if cso then
          for SelectedNumber := 1267 to 1268 do lprintn(SelectedNumber);
        lprintn(1269);
      end
      else if LangChar(1252, 3) = CommandKey then
      begin
        if CanLeaveMessage then
          if (B <> 1) and (L <= lomsg) then lprintn($537)
          else if (B = 1) and (L >= himsg) then lprintn($538)
          else
          begin
            ReadNext := False;
            Direction := -1;
            Backward := True;
          end;
      end
      else if LangChar(1252, 4) = CommandKey then
      begin
        if (not PersonalScan) and (not PrivateArea) then
        begin
          if pynq(LangStr(1316), True) then
          begin
            ReadNext := False;
            AutoRead := True;
            Direction := 1;
            abort := False;
            lprintn(1315);
          end;
        end
        else lprintn(1317);
      end
      else if LangChar(1252, 5) = CommandKey then
      begin
        ReadNext := False;
        Direction := 0;
      end
      else if LangChar(1253, 1) = CommandKey then ForwardMessage(2)
      else if LangChar(1252, 7) = CommandKey then
      begin
        Direction := 0;
        if 31 in mheader^.Attr then lprintn($53C)
        else
        begin
          SkipMessage := False;
          { $2DC7 loads the default validation level used to check deletion. }
          ReadValidationLevel(Config.NewUserLevel);
          if aacs(CurrentMsgArea.SysOpACS) or
             ((ThisUser.SL > CurrentLevel.SL) and fromyou) or
             ((CurrentMsgArea.MBPost <> 1) and toyou) then
          begin
            if CurrentMsgArea.MBFormat = 1 then SkipMessage := True
            else SkipMessage := pynq(LangStr(1341), False);
          end
          else lprintn(1342);
          if SkipMessage then
            if (13 in mheader^.Attr) and (15 in mheader^.Attr) then
              SkipMessage := pynq(LangStr(1345), False);
          if SkipMessage then
          begin
            Include(mheader^.Attr, 31);
            syslog('* Message #' + cstrl(L) + ' deleted.');
            lprintn(1343);
            SkipMessage := (board = 0) and toyou;
            if SkipMessage then
            begin
              if so then SkipMessage := pynq(LangStr(1344), True);
              if SkipMessage then notifyauthor('received' + '');
            end;
            if 0 in mheader^.Attr then
            begin
              SelectedNumber := searchuser(msgfrom(mheader, False), False);
              if SelectedNumber >= 0 then unpostcredit(SelectedNumber);
            end;
            killattach(PJamBuffer(mheader), -1);
            savemhead1(L);
            SetDirectionAfterDelete;
          end;
        end;
        nl;
      end
      else if LangChar(1254, 1) = CommandKey then
      begin
        if not (0 in mheader^.Attr) then lprintn($544)
        else
        begin
          SelectedNumber := searchuser(getsubfield(2, PJamBuffer(mheader)), False);
          if SelectedNumber < 0 then lprintn(1349)
          else
          begin
            SkipMessage := so;
            if not SkipMessage then SkipMessage := checkpw;
            if SkipMessage then uedit(SelectedNumber, True);
          end;
        end;
        nl;
      end
      else if LangChar(1252, 8) = CommandKey then
      begin
        if aacs(CurrentMsgArea.SysOpACS) or (toyou and PrivateArea) then
          ForwardMessage(3)
        else lprintn(1331);
      end
      else if LangChar(1252, 9) = CommandKey then
      begin
        mlastread := L;
        CloseBase := True;
        lprintn(1352);
      end
      else if LangChar(1252, 10) = CommandKey then
      begin
        if PersonalScan or MustDelete then lprintn($54B)
        else
        begin
          LeaveReader := True;
          L := himsg;
          mlastread := L;
          CloseBase := True;
          lprintn(1356);
        end;
      end
      else if LangChar(1253, 2) = CommandKey then
      begin
        showkludge := not showkludge;
        if showkludge then lprintn(1358)
        else lprintn(1359);
      end
      else if LangChar(1253, 3) = CommandKey then ForwardMessage(1)
      else if LangChar(1252, 11) = CommandKey then
      begin
        SelectedNumber := board;
        SkipMessage := False;
        SavedLoadFlag := ScanAreaLoad;
        ScanAreaLoad := True;
        if (0 in mheader^.Attr) or (CurrentMsgArea.mbtype = 1) then lprintn($550)
        else if CurrentMsgArea.mbtype = 2 then SkipMessage := True
        else
        begin
          AddressIndex := CurrentMsgArea.Addr;
          if NetworkSettings.NetAddr[AddressIndex].ReplyNet <> '' then
          begin
            AreaNumber := FindAreaIdx(NetworkSettings.NetAddr[AddressIndex].ReplyNet, True, False);
            if AreaNumber >= 0 then
            begin
              changeboard(AreaNumber);
              SkipMessage := (board = AreaNumber) and (CurrentMsgArea.mbtype = 2);
            end
            else sl1('Netmail area "' + NetworkSettings.NetAddr[AddressIndex].ReplyNet + '" is missing!');
          end;
          if not SkipMessage then lprintn($551);
        end;
        if SkipMessage then
          if not okpost(True) then
          begin
            if board <> SelectedNumber then initbrd(board);
            newmsg(board = SelectedNumber, WriteOK);
            tostat := 8;
            substat := 8;
            edstat := 10;
            inputto(msgfrom(mheader, False), fromaddr(PJamBuffer(mheader)), WriteOK);
            ptl(msgsubj(mheader), True, WriteOK);
            setfrom('' + '');
            checkprivate(WriteOK);
            inmsg(False, True, board = SelectedNumber, lastscan, L, WriteOK);
            if WriteOK then
            begin
              logpost(True);
              if board = SelectedNumber then MsgGetRange;
            end;
            showmsg := True;
          end;
        ScanAreaLoad := SavedLoadFlag;
        if board <> SelectedNumber then initbrd(SelectedNumber);
        nl;
      end
      else if LangChar(1252, 12) = CommandKey then
      begin
        SelectedNumber := board;
        SavedLoadFlag := ScanAreaLoad;
        if ((CurrentMsgArea.mbtype = 1) or ((CurrentMsgArea.mbtype = 3) and (0 in mheader^.Attr))) and (board <> 0) then
          if pynq(LangStr(1365), False) then
          begin
            ScanAreaLoad := True;
            initbrd(0);
          end;
        if not okpost(True) then
        begin
          newmsg(board = SelectedNumber, WriteOK);
          tostat := 8;
          substat := 8;
          edstat := 10;
          inputto(msgto(mheader, False), toaddr(PJamBuffer(mheader)), WriteOK);
          ptl(msgsubj(mheader), True, WriteOK);
          setfrom('' + '');
          checkprivate(WriteOK);
          inmsg(False, True, board = SelectedNumber, lastscan, L, WriteOK);
          if WriteOK then logpost(True);
          showmsg := True;
        end;
        if SelectedNumber = board then MsgGetRange
        else initbrd(SelectedNumber);
        ScanAreaLoad := SavedLoadFlag;
        nl;
      end
      else if LangChar(1252, 13) = CommandKey then
      begin
        post(board);
        showmsg := True;
        nl;
      end
      else if LangChar(1252, 14) = CommandKey then
      begin
        SelectedNumber := board;
        SavedLoadFlag := ScanAreaLoad;
        if ((CurrentMsgArea.mbtype = 1) or ((CurrentMsgArea.mbtype = 3) and (0 in mheader^.Attr))) and (board <> 0) then
          if pynq(LangStr(1365), False) then
          begin
            ScanAreaLoad := True;
            initbrd(0);
          end;
        if not okpost(True) then
        begin
          newmsg(board = SelectedNumber, WriteOK);
          tostat := 8;
          edstat := 10;
          substat := 8;
          inputto(msgfrom(mheader, False), fromaddr(PJamBuffer(mheader)), WriteOK);
          ptl(msgsubj(mheader), True, WriteOK);
          setfrom('' + '');
          checkprivate(WriteOK);
          inmsg(False, True, board = SelectedNumber, lastscan, L, WriteOK);
          if WriteOK then
          begin
            logpost(True);
            if ((board = 0) or (CurrentMsgArea.mbtype = 2)) and ((board = SelectedNumber) and toyou) then
            begin
              SkipMessage := ((board = 0) and (rmsg in ThisUser.AC)) or
                ((CurrentMsgArea.mbtype = 2) and (rnetmaildel in ThisUser.AC));
              if not SkipMessage then SkipMessage := pynq(LangStr($556), True);
              if SkipMessage then
              begin
                Include(mheader^.Attr, 31);
                savemhead1(L);
                SetDirectionAfterDelete;
                lprintn(1367);
              end;
              if board = 0 then notifyauthor('replied to' + '');
            end;
          end;
          showmsg := True;
        end;
        if SelectedNumber = board then MsgGetRange
        else initbrd(SelectedNumber);
        ScanAreaLoad := SavedLoadFlag;
        nl;
      end
      else if LangChar(1252, 15) = CommandKey then
      begin
        if (PersonalScan or (B = 6)) or (B = 5) then
        begin
          if (PrivateArea and (CurrentMsgArea.mbtype = 1)) and (B = 2) then PendingCommand := 2
          else lprintn(1370);
        end
        else PendingCommand := 1;
      end
      else if LangChar(1252, 16) = CommandKey then
      begin
        if not (31 in mheader^.Attr) then lprintn($55F)
        else if aacs(CurrentMsgArea.SysOpACS) or fromyou or
                ((CurrentMsgArea.MBPost <> 1) and toyou) then
        begin
          Exclude(mheader^.Attr, 31);
          syslog('* Message #' + cstrl(L) + ' restored.');
          lprintn(1376);
          savemhead1(L);
        end
        else sprint(LangStr(1377));
      end
      else if LangChar(1254, 2) = CommandKey then
      begin
        CommandLine := expname;
        NodelistInputHelp := LangStr(1391);
        inputset(LangStr(1390), CommandLine, 40,
          ['!', '#'..'&', '(', ')', '-', '.', '0'..'9', ':', '@'..'Z', '\', '^', '_', '{', '}', '~']);
        if CommandLine <> '' then
        begin
          CommandLine := bslash(False, CommandLine);
          stripcols := pynq(LangStr(1392), True);
          exphdr := pynq(LangStr(1393), True);
          if pynq(LangStr(1394), True) then
          begin
            expname := CommandLine;
            Assign(expfile, CommandLine);
            Append(expfile);
            SkipMessage := True;
            case IOResult of
              0: ;
              2:
                begin
                  {$I+}
                  Rewrite(expfile);
                  {$I-}
                end;
            else
              SkipMessage := False;
            end;
            clearparams;
            setparam(1, expname);
            if SkipMessage then
            begin
              ExtractMsgToFile(SkipMessage, L);
              {$I+}
              Close(expfile);
              {$I-}
              setparam(1, expname);
              lprintn(1396);
            end
            else lprintn(1395);
          end;
        end;
        nl;
      end
      else if LangChar(1252, 17) = CommandKey then
      begin
        nl;
        if CurrentMsgArea.ScanType = 2 then lprintn(1017)
        else
        begin
          MsgScanFlags.ReadNew := not MsgScanFlags.ReadNew;
          CloseBase := True;
          if MsgScanFlags.ReadNew then lprintn(1016)
          else lprintn(1015);
          syslog('* ' + aonoff(MsgScanFlags.ReadNew, 'Added' + '', 'Removed' + '') +
            ' "`0E' + CurrentMsgArea.Name + '`07" from scan list');
        end;
        nl;
      end
      else if LangChar(1252, 18) = CommandKey then
      begin
        stripcols := True;
        exphdr := True;
        CommandLine := CurrentMsgArea.FileName + '.' + cstrl(L);
        expname := ConfigDir + '\' + CommandLine;
        Assign(expfile, expname);
        {$I+}
        Rewrite(expfile);
        {$I-}
        ExtractMsgToFile(SkipMessage, L);
        setparam(1, CommandLine);
        lprintn(1396);
        {$I+}
        Close(expfile);
        {$I-}
        Assign(ExportFile, expname);
        OpenFile(ExportFile, 64, 1);
        {$I+}
        AreaNumber := FileSize(ExportFile);
        Close(ExportFile);
        {$I-}
        send1(ConfigDir + '\', CommandLine, AreaNumber, 0, True, False, ThisUser.DefProtocol, SkipMessage);
        kill(expname);
        nl;
      end
      else if LangChar(1253, 4) = CommandKey then
      begin
        if (CurrentMsgArea.Anonymous = 3) and (getsubfield(2, PJamBuffer(mheader)) = LangStr($473)) then
          lprintn(1143)
        else
        begin
          CommandLine := getkludge(2000, 'REALNAME: ' + '', PJamBuffer(mheader));
          if CommandLine <> '' then
          begin
            setkludge(2000, 'REALNAME: ' + '', '' + '', PJamBuffer(mheader));
            Delete(CommandLine, 1, 10);
            setsubfield(2, CommandLine, PJamBuffer(mheader));
            lprintn(1142);
          end
          else doalias(PJamBuffer(mheader), CurrentMsgArea.Anonymous, True);
          savemhead(L);
        end;
        nl;
      end
      else if LangChar(1254, 3) = CommandKey then
      begin
        if not (0 in mheader^.Attr) then lprintn($569)
        else if CurrentMsgArea.mbtype = 1 then lprintn(1386)
        else
        begin
          SkipMessage := 4 in mheader^.Attr;
          if SkipMessage then Exclude(mheader^.Attr, 4)
          else Include(mheader^.Attr, 4);
          syslog('* Message #' + cstrl(L) + ' ' +
            aonoff(SkipMessage, 'no longer' + '', 'now' + '') + ' marked "sent".');
          if SkipMessage then lprintn(1387)
          else lprintn(1388);
          savemhead(L);
        end;
      end;
      { End of command dispatch at $4001. }
      if (not LeaveReader) and (Direction <> 0) then
        if Direction = -1 then
        begin
          if (B <> 1) and (L <= lomsg) then
          begin
            lprintn(1335);
            Backward := False;
            Direction := 1;
            ReadNext := True;
          end
          else if (B = 1) and (L >= himsg) then
          begin
            lprintn(1336);
            Backward := False;
            ReadNext := True;
            Direction := 1;
          end
          else prevmatch(L, B);
        end
        else nextmatch(L, B);
      Direction := 0;
    end;
  end;
  if Displayed and OfferPost and (not Done) and (not abort) and (not HangUp) then
    repeat
      OfferPost := pynq(LangStr(1275), False);
      if OfferPost then post(board)
      else nl;
    until (not OfferPost) or HangUp;
  if CloseBase then savezscanr;
end;

end.
