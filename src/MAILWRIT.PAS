{ Message composition and subject entry. }
unit MAILWRIT;

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, MsgCtrl;

procedure editorheader(Width: Integer);
procedure newmsg(B: Boolean; var Ok: Boolean); { $0037 }
procedure ptl(S: String; B: Boolean; var Ok: Boolean); { $02E7 }
procedure getorigin;
procedure setfrom(S: String); { $06D4 }

procedure inputto(S: String; T: String; var Ok: Boolean); { $0FCD }

procedure checkprivate(var Ok: Boolean);
procedure saveit(A, B: Boolean);

procedure doalias(Header: PJamBuffer; Action: Byte; Automatic: Boolean);

procedure stripkludges(KeepKludges: Boolean; ExtractSeenBy: Byte; Header: PJamBuffer);

procedure readmsgfile(FileName: String; A, B: Boolean; var Ok: Boolean; var FirstLine: Integer);
procedure inmsg(Anon, B2, B3: Boolean; L: LongInt; var UserNum: LongInt; var Ok: Boolean); { $679D }
function msgempty: Boolean;
procedure trimmsg;

procedure doanon;
procedure countlines(var Lines: Word);
procedure getlinelen(StartAt: LongInt; var LineLength: LongInt);
procedure findline(LineNumber: Integer; var StartAt, LineLength: LongInt);
function linetext(StartAt, LineLength: LongInt): String;

procedure doquote;
procedure writemsginf;
procedure killmsgtmp;

type
  CopyRecipient = packed record
    Name: String[36];  { +0x00 Name in CopyRecipient }
    Address: String[25];  { +0x25 Address in CopyRecipient }
  end;
  CrossPostArea = packed record
    DisplayNumber, AreaIndex: Integer;  { +0x00 Display number and area index in CrossPostArea }
    Name: String[36];  { +0x04 Name in CrossPostArea }
  end;

procedure EditCopyRecipients;
procedure EditCrossPostAreas;
procedure AttachMessageFile;

var
  { Public for DGROUP address matching. }
  PendingEditorInput: String[50];  { Pending editor input in MAILWRIT }
  MessageTextLength: LongInt;  { Message text length in MAILWRIT }
  CrossPostCount, CopyRecipientCount: Byte;  { Cross post count and copy recipient count }
  CrossPostAreas: array[1..10] of CrossPostArea;  { Cross post areas table }
  CopyRecipients: array[1..20] of CopyRecipient;  { Copy recipients table }

implementation

uses
  FILETAG, Common3, DosFile, MsgKludg, Logon2, Misc1, Nodelist, MsgBase,
  File1, FileUtil, FileCopy, ProtList, Crt, Dos, Doors;

{ Compose a new message for the current base. }
procedure newmsg(B: Boolean; var Ok: Boolean);
var
  ReplyID: String[50];  { Reply ID from getsubfield }
begin
  Ok := True;
  if Config.MinSpaceForPost > freek(exdrv(CurrentMsgArea.MsgPath)) then
  begin
    lprintn(1095);
    syslog('`0C>>> ' + CurrentMsgArea.MsgPath + ' full (not enough space to save a message)!`07');
    Ok := False;
  end;
  FillChar(PJamBuffer(msgptr)^.Header, SizeOf(JamHdrRec), 0);
  PJamBuffer(msgptr)^.Header.Signature[1] := 'J';
  PJamBuffer(msgptr)^.Header.Signature[2] := 'A';
  PJamBuffer(msgptr)^.Header.Signature[3] := 'M';
  PJamBuffer(msgptr)^.Header.Revision := 1;
  PJamBuffer(msgptr)^.Header.PasswordCRC := -1;
  PJamBuffer(msgptr)^.Header.MsgIDCRC := -1;
  PJamBuffer(msgptr)^.Header.ReplyCRC := -1;
  PJamBuffer(msgptr)^.Header.Attribute := [jlocal];
  if CurrentMsgArea.mbtype = 2 then
  begin
    if (cso and (nhold in NetworkSettings.Flags)) or (nholduser in NetworkSettings.Flags) then
      Include(PJamBuffer(msgptr)^.Header.Attribute, jhold);
    if ncrash in NetworkSettings.Flags then
      Include(PJamBuffer(msgptr)^.Header.Attribute, jcrash);
    if nkill in NetworkSettings.Flags then
      Include(PJamBuffer(msgptr)^.Header.Attribute, jkillsent);
  end;
  if CurrentMsgArea.MBPost = 2 then
    Include(PJamBuffer(msgptr)^.Header.Attribute, jprivate);
  if B then
  begin
    ReplyID := getsubfield(4, PJamBuffer(mheader));
    if ReplyID <> '' then
    begin
      addsubfield(5, ReplyID, msgptr);
      PJamBuffer(msgptr)^.Header.ReplyCRC := crc32str(getsubfield(4, PJamBuffer(mheader)));
    end;
  end;
end;

{ Call clearparams and setparam from ptl. }
procedure ptl(S: String; B: Boolean; var Ok: Boolean);

  { Prompt for subject and update NodelistInputHelp. }
  procedure PromptSubject(Prompt: String);
  var
    NewSubject: String;  { New subject for PromptSubject }
  begin
    Ok := False;
    NodelistInputHelp := LangStr(1096);
    if substat <> 10 then
      NodelistInputHelp := S;
    NewSubject := S;
    input(Prompt, NewSubject, 71, 0, 0);
    if NewSubject <> '' then
    begin
      S := NewSubject;
      Ok := True;
    end
    else if substat <> 10 then
      Ok := True;
  end;

begin
  clearparams;
  if not Ok then Exit;
  S := rtrim(S);
  case substat of
    11: ;
    9: begin
         setparam(1, S);
         lprintn(1097);
       end;
    8: begin
         if B then
           if allcaps(Copy(S, 1, 3)) <> 'RE:' then
             S := 'Re: ' + S;
         setparam(1, S);
         PromptSubject(LangStr(1098));
       end;
    10: PromptSubject(LangStr(1099));
  end;
  if Ok then
    setsubfield(6, S, msgptr);
end;

{ Check private and update Recipient. }
procedure checkprivate(var Ok: Boolean);
var
  Recipient: String[120];  { Recipient from msgto }
begin
  if not Ok then Exit;
  if CurrentMsgArea.MBPost <> 3 then Exit;
  if (not aacs(Config.normprivpost)) or (rpostpvt in ThisUser.AC) then Exit;
  Recipient := msgto(msgptr, False);
  if (allcaps(Recipient) = 'ALL') or (Recipient = '') then Exit;
  if pynq(LangStr(1127), False) then
    Include(PJamBuffer(msgptr)^.Header.Attribute, jprivate)
  else
    Exclude(PJamBuffer(msgptr)^.Header.Attribute, jprivate);
end;

{ Retrieve origin and update PostingAKA. }
procedure getorigin;
var
  Address: String[120];  { Address from toaddr }
  Zone, Net, Ignored: Word;  { Zone, net and ignored for getorigin }

  { Update PostingAKA for getorigin. }
  procedure MatchAKA(Zone, Net: Word);
  var
    I: Integer;
  begin
    for I := 1 to 20 do
      with NetworkSettings.NetAddr[I] do
        if (AKAZone <> 0) and (AKAZone = Zone) and (AKANet = Net) then
        begin
          PostingAKA := I;
          Break;
        end;
  end;

  { Compare network addresses. }
  procedure MatchAddress(Zone, Net: Word);
  var
    I: Integer;
  begin
    for I := 1 to 20 do
      with NetworkSettings.NetAddr[I] do
        if (Addr.Zone = Zone) and ((Addr.Net = Net) or (Net = 0)) then
        begin
          PostingAKA := I;
          Break;
        end;
  end;

begin
  PostingAKA := CurrentMsgArea.Addr;
  if PostingAKA = 0 then
  begin
    if CurrentMsgArea.mbtype = 2 then
    begin
      Address := toaddr(msgptr);
      if parseaddr(Address, Zone, Net, Ignored, Ignored) then
      begin
        MatchAKA(Zone, Net);
        if PostingAKA = 0 then MatchAKA(Zone, 0);
        if PostingAKA = 0 then MatchAddress(Zone, Net);
        if PostingAKA = 0 then MatchAddress(Zone, 0);
      end;
    end;
    if PostingAKA = 0 then PostingAKA := 1;
  end;
  if CurrentMsgArea.mbtype = 2 then
  begin
    with NetworkSettings.NetAddr[PostingAKA] do
      Address := addrstr(Addr.Zone, Addr.Net, Addr.Node, Addr.Point);
    if Address <> '' then setsubfield(0, Address, msgptr);
  end;
end;

{ Call setsubfield and getorigin from setfrom. }
procedure setfrom(S: String);
begin
  if edstat <> 9 then
    if mbrealname in CurrentMsgArea.MStatus then
      S := ThisUser.RealName
    else
      S := ThisUser.Name;
  setsubfield(2, S, msgptr);
  getorigin;
end;

{ Update tostat and LookupAvailable during inputto. }
procedure inputto(S: String; T: String; var Ok: Boolean);
var
  Interactive, AddressFound, LookupAvailable: Boolean;  { Interactive, address found and lookup available flag for inputto }
  Zone, Net, Node, Point: Word;  { Zone, net, node and point for inputto }

  { Update UserNum and MailRecipient for inputto. }
  procedure FollowMailbox(var Name: String);
  var
    UserNum: LongInt;  { Record position for UserFile }
    Done: Boolean;  { Signals completion of the loop }
    Hops: Byte;  { Hops for FollowMailbox }
  begin
    UserNum := searchuser(Name, False);
    if UserNum = CurrentUserNum then MailRecipient := ThisUser
    else
    begin
      OpenFile(UserFile, 64, SizeOf(UserRec));
      Seek(UserFile, UserNum);
      Read(UserFile, MailRecipient);
      Close(UserFile);
    end;
    Done := False;
    Ok := True;
    Hops := 0;
    while not Done and not HangUp do
      if (MailRecipient.RealName = ThisUser.RealName) and
         (not aacs(CurrentFileArea.SysopACS)) then
      begin
        if Hops = 0 then nl;
        lprintn(1106);
        Done := True;
        Ok := False;
      end
      else if MailRecipient.Mailbox = '' then Done := True
      else if allcaps(MailRecipient.Mailbox) = 'CLOSED' then
      begin
        if Hops = 0 then nl;
        lprintn(1107);
        Done := True;
        Ok := False;
      end
      else
      begin
        if Hops = 0 then nl;
        if Hops = 5 then
        begin
          lprintn(1108);
          Ok := False;
          Done := True;
        end
        else
        begin
          Inc(Hops);
          setparam(1, MailRecipient.Mailbox);
          lprintn(1109);
          Name := MailRecipient.Mailbox;
          UserNum := searchuser(Name, False);
          if UserNum = CurrentUserNum then MailRecipient := ThisUser
          else if UserNum >= 0 then
          begin
            OpenFile(UserFile, 64, SizeOf(UserRec));
            Seek(UserFile, UserNum);
            Read(UserFile, MailRecipient);
            Close(UserFile);
          end
          else
          begin
            lprintn(1110);
            Ok := False;
            Done := True;
          end;
        end;
      end;
  end;

  { Prompt for recipient and update NodelistInputHelp. }
  procedure PromptRecipient(Prompt: String);
  var
    Name: String[36];  { Name from trim }
    Flags: Integer;  { Flags for PromptRecipient }
    UserNum: LongInt;  { Record position for UserFile }
    Done: Boolean;  { Signals completion of the loop }
  begin
    repeat
      NodelistInputHelp := LangStr(1096);
      if tostat <> 10 then NodelistInputHelp := S;
      Name := '';
      Flags := 3;
      if mbinternet in CurrentMsgArea.MStatus then Flags := 0;
      input(Prompt, Name, 36, Flags, 0);
      Name := trim(Name);
      if mbinternet in CurrentMsgArea.MStatus then
      begin
        Done := (Name = '') or ((Pos('@', Name) > 1) and (Length(Name) <> Pos('@', Name)));
        if not Done then lprintn($46A);
      end
      else if (Name = '?') and Config.EmailList and (CurrentMsgArea.mbtype = 1) and (CurrentMsgArea.MBPost = 2) then
      begin
        ulist(aonoff(mbrealname in CurrentMsgArea.MStatus, 'R;', '') + '!');
        setparam(1, S);
        Done := False;
      end
      else Done := True;
    until Done or HangUp;
    Ok := False;
    if Name <> '' then
    begin
      if allcaps(Name) = 'SYSOP' then Name := Config.SysopName;
      if (CurrentMsgArea.mbtype <> 1) or (CurrentMsgArea.MBPost <> 2) then Ok := True
      else
      begin
        UserNum := finduser(Name);
        if UserNum >= 0 then
        begin
          if UserNum = CurrentUserNum then MailRecipient := ThisUser
          else
          begin
            OpenFile(UserFile, 64, SizeOf(UserRec));
            Seek(UserFile, UserNum);
            Read(UserFile, MailRecipient);
            Close(UserFile);
          end;
          if lockedout in MailRecipient.Status then UserNum := -1;
        end;
        if UserNum >= 0 then FollowMailbox(Name)
        else lprintn(1105);
      end;
      S := Name;
    end
    else if tostat <> 10 then Ok := True;
  end;

  { Prompt for address and update NodelistInputHelp. }
  procedure PromptAddress(Prompt: String);
  var
    Address: String[36];  { Address for PromptAddress }
    Reserved: String[53]; { preserves the original editor stack frame }
  begin
    Ok := False;
    NodelistInputHelp := LangStr(1096);
    if tostat <> 10 then NodelistInputHelp := T;
    Address := '';
    input(Prompt, Address, 25, 1, 0);
    if Address <> '' then
    begin
      Ok := parseaddr(Address, Zone, Net, Node, Point);
      if Ok then
      begin
        Ok := False;
        if Zone = 0 then Zone := NetworkSettings.NetAddr[CurrentMsgArea.Addr].Addr.Zone;
        if Net = 0 then Net := NetworkSettings.NetAddr[CurrentMsgArea.Addr].Addr.Net;
        lpromptn(1116);
        Ok := nodeexists(Zone, Net, Node);
        setparam(1, addrstr(NodelistZone, NodelistEntry.Net, NodelistEntry.Node, Point));
        if Ok then
        begin
          lprintn(1119);
          if (ThisUser.Debit + NodelistRecord.Cost > ThisUser.Credit) and
             (NodelistRecord.Cost <> 0) and not (mbnocredit in CurrentMsgArea.MStatus) then
          begin
            lprintn(1120);
            Ok := False;
          end
          else
          begin
            PJamBuffer(msgptr)^.Header.Cost := NodelistRecord.Cost;
            T := addrstr(NodelistZone, NodelistEntry.Net, NodelistEntry.Node, Point);
            AddressFound := True;
          end;
        end
        else
        begin
          lprintn(1118);
          if cso then
            if pynq(LangStr(1121), True) then
            begin
              T := addrstr(NodelistZone, NodelistEntry.Net, NodelistEntry.Node, Point);
              Ok := True;
              AddressFound := True;
            end;
        end;
      end
      else lprintn(1122);
    end
    else if tostat <> 10 then Ok := True;
  end;

begin
  clearparams;
  if not Ok then Exit;
  if (mbinternet in CurrentMsgArea.MStatus) and (CurrentMsgArea.mbtype = 3) then
  begin
    tostat := 9;
    S := 'All';
  end;
  if (CurrentMsgArea.MBPost <> 2) and (tostat = 10) then
  begin
    tostat := 8;
    S := 'All';
  end;
  case tostat of
    11: ;
    9: begin
         setparam(1, S);
         lprintn(1101);
       end;
    8: begin
         setparam(1, S);
         if (CurrentMsgArea.mbtype = 2) and (mbinternet in CurrentMsgArea.MStatus) then
           PromptRecipient(LangStr(1126))
         else PromptRecipient(LangStr(1102));
       end;
    10: if Config.EmailList and (CurrentMsgArea.mbtype = 1) then PromptRecipient(LangStr($44F))
        else if (CurrentMsgArea.mbtype = 2) and (mbinternet in CurrentMsgArea.MStatus) then PromptRecipient(LangStr($468))
        else PromptRecipient(LangStr(1104));
  end;
  if Ok then setsubfield(3, S, msgptr);
  if not (Ok and (CurrentMsgArea.mbtype = 2)) then Exit;
  clearparams;
  if (mbinternet in CurrentMsgArea.MStatus) and (NetworkSettings.UUCPGate.Zone <> 0) then
    T := addrstr(NetworkSettings.UUCPGate.Zone, NetworkSettings.UUCPGate.Net,
                        NetworkSettings.UUCPGate.Node, NetworkSettings.UUCPGate.Point)
  else
  begin
    LookupAvailable := nlexists;
    Interactive := (tostat <> 11) and (tostat <> 9);
    if Interactive then
      if LookupAvailable and Config.Nodelookup then
        if pynq(LangStr(1112), False) then nlsearch('');
    AddressFound := False;
    case tostat of
      11: AddressFound := True;
      9: begin
           setparam(1, T);
           lprintn(1113);
           AddressFound := True;
         end;
      8: begin
           setparam(1, T);
           PromptAddress(LangStr(1114));
         end;
      10: if mbinternet in CurrentMsgArea.MStatus then PromptAddress(LangStr(1129))
          else PromptAddress(LangStr(1115));
    end;
    if LookupAvailable and Ok and not AddressFound then
    begin
      lpromptn(1116);
      if parseaddr(T, Zone, Net, Node, Point) then
        AddressFound := nodeexists(Zone, Net, Node);
      if AddressFound then
      begin
        lprintn(1117);
        PJamBuffer(msgptr)^.Header.Cost := NodelistRecord.Cost;
      end
      else
      begin
        lprintn(1118);
        Ok := False;
      end;
    end;
    if (Ok and Interactive) and not (mbinternet in CurrentMsgArea.MStatus) then
      if cso then
      begin
        if pynq(LangStr($463), nhold in NetworkSettings.Flags) then
          Include(PJamBuffer(msgptr)^.Header.Attribute, jhold)
        else Exclude(PJamBuffer(msgptr)^.Header.Attribute, jhold);
        if pynq(LangStr($464), ncrash in NetworkSettings.Flags) then
          Include(PJamBuffer(msgptr)^.Header.Attribute, jcrash)
        else Exclude(PJamBuffer(msgptr)^.Header.Attribute, jcrash);
        if pynq(LangStr($465), nkill in NetworkSettings.Flags) then
          Include(PJamBuffer(msgptr)^.Header.Attribute, jkillsent)
        else Exclude(PJamBuffer(msgptr)^.Header.Attribute, jkillsent);
      end;
  end;
  if Ok then
    if T <> '' then setsubfield(1, T, msgptr);
end;

{ Update Rename and Name during doalias. }
procedure doalias(Header: PJamBuffer; Action: Byte; Automatic: Boolean);
var
  Rename: Boolean;  { Rename from pynq }
  Choice: Char;  { Selected option }
  Name: String[100];  { Name from getkludge }

  { Set name using addsubfield. }
  procedure SetName(NewName: String);
  begin
    addsubfield(2000, 'REALNAME: ' + getsubfield(2, Header), Header);
    setsubfield(2, NewName, Header);
  end;

begin
  case Action of
    1: if Automatic then lprintn(1131);
    2: begin
         if Automatic then
         begin
           lprintn(1132);
           Rename := True;
         end
         else Rename := pynq(LangStr(1133), False);
         if Rename then SetName(LangStr(1139));
       end;
    3: begin
         SetName(LangStr(1139));
         if Automatic then lprintn(1134);
       end;
    4: begin
         clearparams;
         setparam(1, msgfrom(Header, False));
         lprintn(1135);
         lpromptn(1136);
         onek(Choice, #13'123');
         if Choice = '1' then SetName(LangStr(1141))
         else if Choice = '2' then SetName(LangStr(1140))
         else if Choice = '3' then
         begin
           Name := getkludge(2000, 'REALNAME: ', Header);
           if Name <> '' then
           begin
             setkludge(2000, 'REALNAME: ', '', Header);
             Delete(Name, 1, 10);
             setsubfield(2, Name, Header);
           end;
         end;
       end;
    5: begin
         clearparams;
         setparam(1, msgfrom(Header, False));
         lprintn(1137);
         Name := '';
         input(LangStr(1138), Name, 36, 0, 0);
         if Name <> '' then SetName(Name);
       end;
  end;
end;

{ Update Anonymity and PrivatePost during doanon. }
procedure doanon;
var
  Anonymity: Integer;  { Anonymity for doanon }
  PrivatePost: Boolean;  { Private post flag for doanon }
begin
  Anonymity := CurrentMsgArea.Anonymous;
  PrivatePost := jprivate in PJamBuffer(msgptr)^.Header.Attribute;
  if Anonymity <> 3 then
    if ((not aacs(Config.anonprivpost)) and PrivatePost) or
       (not PrivatePost and (not aacs(Config.anonpubpost))) or
       (rpostan in ThisUser.AC) then
      Anonymity := 1;
  doalias(msgptr, Anonymity, False);
end;

{ Count lines. }
procedure countlines(var Lines: Word);
var
  I: Word;
begin
  Lines := 1;
  for I := 1 to Word(msglen) do
    if (msgbuf^[I] = #13) or (msgbuf^[I] = #141) then Inc(Lines);
  if (msgbuf^[msglen] <> #13) and (msgbuf^[msglen] <> #141) then Inc(Lines);
end;

{ Retrieve linelen and update LineLength. }
procedure getlinelen(StartAt: LongInt; var LineLength: LongInt);
var
  I: Word;
begin
  LineLength := 0;
  if StartAt = 0 then Exit;
  for I := Word(StartAt) to Word(msglen) do
  begin
    Inc(LineLength);
    if (msgbuf^[I] = #13) or (msgbuf^[I] = #141) then Break;
  end;
end;

{ Find line and update CurrentLine. }
procedure findline(LineNumber: Integer; var StartAt, LineLength: LongInt);
var
  I, CurrentLine: Word;  { I and current line for findline }
begin
  I := 1;
  CurrentLine := 1;
  StartAt := 0;
  for I := 1 to Word(msglen) do
  begin
    if CurrentLine = LineNumber then
    begin
      StartAt := I;
      Break;
    end;
    if (msgbuf^[I] = #13) or (msgbuf^[I] = #141) then Inc(CurrentLine);
  end;
  getlinelen(StartAt, LineLength);
end;

{ Retrieve the text of the selected line. }
function linetext(StartAt, LineLength: LongInt): String;
var
  Text: String;  { Text for linetext }
begin
  Text := '';
  if StartAt > 0 then
  begin
    Move(msgbuf^[StartAt], Text[1], LineLength);
    Text[0] := Chr(LineLength);
  end;
  linetext := Text;
end;

{ Update ReadAt and WriteAt during saveit. }
procedure saveit(A, B: Boolean);
var
  BoxWidth, Indent, ReadAt, WriteAt, Last: Integer;  { Box width, indent, read at, write at and last for saveit }
  Stamp: LongInt;  { Stamp for saveit }
  Command: String[5];  { Command being processed }
  Line: String;  { Line for saveit }
  Ch: Char;
  Footer: String[120];  { Footer from substitute }
begin
  if (mbstrip in CurrentMsgArea.MStatus) or (mbstripcolour in CurrentMsgArea.MStatus) then
  begin
    ReadAt := 1;
    WriteAt := 1;
    Line := #13;
    while ReadAt <= msglen do
    begin
      Ch := msgbuf^[ReadAt];
      Line := Line + msgbuf^[ReadAt];
      msgbuf^[WriteAt] := msgbuf^[ReadAt];
      Inc(WriteAt);
      Inc(ReadAt);
      if Ch = '`' then
      begin
        if ReadAt < msglen then
          if (msgbuf^[ReadAt] in ['0'..'9', 'A'..'F']) and
             (msgbuf^[Succ(ReadAt)] in ['0'..'9', 'A'..'F']) then
          begin
            Dec(WriteAt);
            Inc(ReadAt, 2);
          end;
      end
      else if Ch = '|' then
      begin
        if ReadAt < msglen then
          if (msgbuf^[ReadAt] in ['0'..'3']) and (msgbuf^[ReadAt] in ['0'..'9']) then
          begin
            Dec(WriteAt);
            Inc(ReadAt, 2);
          end;
      end
      else if Ch = #13 then
      begin
        Command := Copy(Line, 1, 3);
        if Command = '`#(' then
        begin
          Dec(WriteAt, Length(Line));
          Dec(ReadAt, Length(Line));
          deletetext(ReadAt, Length(Line));
          Line := Copy(Line, 4, 255);
          Last := Length(Line);
          if Line[Last] = #13 then Delete(Line, Last, 1);
          Indent := 0;
          if ThisUser.LineLen > lenn(Line) then
            Indent := (ThisUser.LineLen - lenn(Line)) div 2;
          Line := replicate(' ', Indent) + Line + #13;
          inserttext(ReadAt, Line);
        end
        else if Command = '`#[' then
        begin
          Dec(WriteAt, Length(Line));
          Dec(ReadAt, Length(Line));
          deletetext(ReadAt, Length(Line));
          Line := Copy(Line, 4, 255);
          Last := Length(Line);
          if Line[Last] = #13 then Delete(Line, Last, 1);
          BoxWidth := lenn(Line) + 4;
          if ThisUser.LineLen <= BoxWidth then Indent := 0
          else Indent := (ThisUser.LineLen - BoxWidth) div 2;
          if mb8bit in CurrentMsgArea.MStatus then
            Line := replicate(' ', Indent) + '`09.' +
                    replicate('-', BoxWidth - 2) + '.' + #13 +
                    replicate(' ', Indent) + '`09|`0B ' + Line + '`09 |' + #13 +
                    replicate(' ', Indent) + '`09`' +
                    replicate('-', BoxWidth - 2) + '''' + #13
          else
            Line := replicate(' ', Indent) + '`09' + #214 +
                    replicate(#196, BoxWidth - 2) + #183 + #13 +
                    replicate(' ', Indent) + '`09' + #186 + '`0B ' + Line + '`09 '#186 + #13 +
                    replicate(' ', Indent) + '`09'#211 +
                    replicate('-', BoxWidth - 2) + #189 + #13;
          inserttext(ReadAt, Line);
        end;
        Line := '';
      end;
    end;
    msglen := WriteAt - 1;
  end;
  if A then
  begin
    MessageTextLength := msglen;
    Footer := '';
    Stamp := ltime;
    if CurrentMsgArea.mbtype <> 1 then
    begin
      if edstat = 9 then getorigin
      else setfrom('');
      with NetworkSettings.NetAddr[PostingAKA].Addr do
      begin
        if mbinternet in CurrentMsgArea.MStatus then Footer := StartupText[4]
        else if B then Footer := StartupText[3]
        else Footer := StartupText[2];
        Line := addrstr(Zone, Net, Node, Point);
        Footer := Footer + Copy(' * Origin: ' + CurrentMsgArea.Origin, 1, 76 - Length(Line)) +
                  ' (' + Line + ')' + #13;
        Line := Line + ' ' + lowcase(hexlong(crc32str(CurrentMsgArea.FileName) + Stamp + Node));
      end;
      setsubfield(4, Line, msgptr);
      PJamBuffer(msgptr)^.Header.MsgIDCRC := crc32str(Line);
      Footer := substitute(Footer, '~CN', cstrl(NodeNumber));
      if Config.MultiNode then Footer := substitute(Footer, '~CF', NodeData.NodePhone);
      if mbaddtear in CurrentMsgArea.MStatus then addtext(Footer);
    end;
    if ((CurrentMsgArea.mbtype = 1) or not (mbaddtear in CurrentMsgArea.MStatus)) and B then
      addtext(substitute(StartupText[3], '---', '~~~'));
    if (CurrentMsgArea.mbtype = 2) and (mbinternet in CurrentMsgArea.MStatus) and Config.AntiqueUUCP then
    begin
      Line := getsubfield(3, msgptr);
      setsubfield(3, 'UUCP', msgptr);
      inserttext(1, 'To: ' + Line + #13);
    end;
    PJamBuffer(msgptr)^.Header.Date := Stamp;
    case CurrentMsgArea.mbtype of
      2: Include(PJamBuffer(msgptr)^.Header.Attribute, jtypenet);
      3: Include(PJamBuffer(msgptr)^.Header.Attribute, jtypeecho);
      else Include(PJamBuffer(msgptr)^.Header.Attribute, jtypelocal);
    end;
    if CurrentMsgArea.mbtype <> 1 then setsubfield(7, StartupText[1], msgptr);
  end;
  PJamBuffer(msgptr)^.Header.TextLen := msglen;
end;

{ Update Width and Position during doquote. }
procedure doquote;
var
  F: Text;  { File opened using ConfigDir }
  UnusedCounter: LongInt; { original local slot }
  Position, Width: LongInt;  { Position and width for doquote }
  UnusedFlag: Integer; { original local slot }
  Sender, Carry: String;  { Sender and carry for doquote }
  Prefix: String[10];  { Prefix for doquote }
  Done, ParagraphEnd: Boolean;  { Done and paragraph end flag for doquote }

  { Build prefix and update Sender. }
  procedure MakePrefix;
  var
    SpaceAt: Integer;  { Index into Sender }
  begin
    Sender := trim(msgfrom(mheader, False));
    if Sender = LangStr(1141) then Prefix := '"A"> '
    else if Sender = LangStr(1140) then Prefix := '"PP"> '
    else if Sender = LangStr(1139) then Prefix := '??> '
    else if Sender = '' then Prefix := '> '
    else
    begin
      Prefix := Sender[1];
      SpaceAt := Pos(' ', Sender);
      if SpaceAt = 0 then Prefix := Copy(Sender, 1, 2)
      else
        while (SpaceAt > 0) and (Length(Prefix) < 8) do
        begin
          while (Sender[SpaceAt] = ' ') and (Length(Sender) >= SpaceAt) do Inc(SpaceAt);
          Prefix := Prefix + Sender[SpaceAt];
          Sender := Copy(Sender, SpaceAt, 255);
          SpaceAt := Pos(' ', Sender);
        end;
      Prefix := Prefix + '> ';
    end;
  end;

  { Update Line for doquote. }
  procedure FilterQuote(var Line: String);
  var
    I: Integer;
  begin
    Line := stripcolor(Line);
    if (mbansi in CurrentMsgArea.MStatus) or (mb8bit in CurrentMsgArea.MStatus) then
      for I := 1 to Length(Line) do
      begin
        if (Line[I] = #27) and (mbansi in CurrentMsgArea.MStatus) then Line[I] := #250;
        if (Line[I] in [#127..#140, #142..#255]) and (mb8bit in CurrentMsgArea.MStatus) then Line[I] := '*';
      end;
  end;

  { Write quote and update Line. }
  procedure WriteQuote(Line: String);
  begin
    if iskludge(Line) then Exit;
    if istear(Line) or isorigin(Line) then Line[2] := '!';
    if (Line <> '') and not isquote(Line) then Line := Prefix + Line;
    WriteLn(F, Line);
  end;

  { Read quoted message text. }
  function ReadQuote(var Index: LongInt): String;
  var
    ScanAt, WrapAt: Integer;  { Scan at and wrap at for ReadQuote }
    Ch: Char;
    Line: String;  { Line for ReadQuote }
    Complete: Boolean;  { Complete flag for ReadQuote }
  begin
    Ch := #0;
    Line := Carry;
    Carry := '';
    Complete := False;
    if (Length(Line) >= Width) or (ParagraphEnd and (Length(Line) > 0)) then
      Complete := True
    else ParagraphEnd := False;
    while not Complete do
    begin
      Ch := msgbuf^[Index];
      Inc(Index);
      if (Ch <> #10) and (Ch <> #13) and (Ch <> #141) then Line := Line + Ch;
      if (Length(Line) = 160) or (Index > 65535) or (Index > msglen) then Complete := True;
      if not Complete and (Ch = #13) then
        if Config.SmartQuote then
          if (Line = '') or (iskludge(Line) or isquote(Line)) then Complete := True
          else
          begin
            ScanAt := Index;
            while not Complete and (ScanAt <= Index + 10) do
              if msgbuf^[ScanAt] = #10 then Inc(ScanAt)
              else if msgbuf^[ScanAt] = ' ' then Inc(ScanAt)
              else if msgbuf^[ScanAt] = #13 then Complete := True
              else Break;
            if not Complete then Complete := ScanAt >= Index + 10;
            if not Complete then Line := Line + ' ';
          end
        else Complete := True;
    end;
    if Ch = #13 then ParagraphEnd := True;
    if Config.SmartQuote and not ParagraphEnd then
      while ((msgbuf^[Index] = #10) or (msgbuf^[Index] = ' ')) and (Index < msglen) and (Index < 65535) do Inc(Index);
    if not iskludge(Line) then
    begin
      FilterQuote(Line);
      WrapAt := Pos('>', Line);
      if (WrapAt > 0) and (WrapAt < 5) and (Length(Line) <= 78) then WrapAt := 0
      else WrapAt := 1;
      if (WrapAt > 0) and (Length(Line) >= Width) then
      begin
        WrapAt := 1;
        Complete := Length(Line) - Width > 10;
        while WrapAt < Width do Inc(WrapAt);
        if Pos(' ', Copy(Line, 1, WrapAt)) > 0 then
          while (Line[WrapAt] <> ' ') and (WrapAt > 0) do Dec(WrapAt);
        if Complete or Config.SmartQuote then Carry := Copy(Line, WrapAt + 1, 255);
        Line := Copy(Line, 1, WrapAt);
      end;
    end;
    ReadQuote := Line;
  end;

begin
  Assign(F, ConfigDir + '\MSGTMP');
  Rewrite(F);
  MakePrefix;
  Width := ThisUser.LineLen - 10;
  Position := 1;
  Carry := '';
  Done := False;
  while not Done and not HangUp do
    if (Position > msglen) or (Position > 65535) then Done := True
    else
    begin
      WriteQuote(ReadQuote(Position));
      if ParagraphEnd then
        while Carry <> '' do WriteQuote(ReadQuote(Position));
    end;
  if Carry <> '' then WriteQuote(Carry);
  Close(F);
end;

{ Write msginf. }
procedure writemsginf;
var
  F: Text;  { File opened using ConfigDir }
begin
  Assign(F, ConfigDir + '\MSGINF');
  Rewrite(F);
  WriteLn(F, msgfrom(msgptr, CurrentMsgArea.mbtype = 2));
  WriteLn(F, msgto(msgptr, CurrentMsgArea.mbtype = 2));
  WriteLn(F, msgsubj(msgptr));
  WriteLn(F, cmbase(True, board));
  WriteLn(F, stripcolor(CurrentMsgArea.Name));
  WriteLn(F, 'NO');
  Close(F);
end;

{ Call kill from killmsgtmp. }
procedure killmsgtmp;
begin
  kill(ConfigDir + '\MSGTMP');
  kill(ConfigDir + '\MSGINF');
end;

{ Edit orheader using lprint. }
procedure editorheader(Width: Integer);
begin
  lprint(mln(LangStr(1224), Width - 1 - lenn(LangStr(1225))) +
                 LangStr(1225));
end;

{ Check whether the message has any text. }
function msgempty: Boolean;
var
  I: LongInt;
  C: Char;
begin
  msgempty := True;
  for I := 1 to msglen do
  begin
    C := msgbuf^[I];
    if (C <> #13) and (C <> #141) and (C <> ' ') then
    begin
      msgempty := False;
      Break;
    end;
  end;
end;

{ Update WriteAt and ReadAt during stripkludges. }
procedure stripkludges(KeepKludges: Boolean; ExtractSeenBy: Byte; Header: PJamBuffer);
var
  ReadAt, WriteAt, LineStart: LongInt;  { Read at, write at and line start for stripkludges }
  Ch: Char;
  Line: String;  { Line for stripkludges }
begin
  WriteAt := 0;
  ReadAt := 1;
  while ReadAt <= msglen do
  begin
    LineStart := WriteAt + 1;
    Line := '';
    repeat
      Ch := msgbuf^[ReadAt];
      if (Ch = #27) and (mbansi in CurrentMsgArea.MStatus) then Ch := #250;
      if (mb8bit in CurrentMsgArea.MStatus) and (Ch in [#127..#140, #142..#255]) then Ch := '*';
      if Ch <> #10 then
      begin
        Inc(WriteAt);
        msgbuf^[WriteAt] := Ch;
        Line := Line + Ch;
      end;
      Inc(ReadAt);
    until (Length(Line) = 255) or (Ch = #13) or (Ch = #141) or (ReadAt > msglen);
    if Line[Length(Line)] = #141 then
      if (Pos('>', Line) in [1..5]) or (mbinternet in CurrentMsgArea.MStatus) then
        msgbuf^[Length(Line) + LineStart] := #13;
    if (isorigin(Line) or istear(Line)) and not KeepKludges then
      msgbuf^[LineStart + 1] := '!'
    else if iskludge(Line) then
    begin
      if ExtractSeenBy = 1 then
        parsekludge(Copy(Line, 1, Length(Line) - 1), Header);
      Dec(WriteAt, Length(Line));
    end;
  end;
  msglen := WriteAt;
end;

{ Update OldLength during trimmsg. }
procedure trimmsg;
var
  C: Char;
  OldLength: LongInt;  { Old length for trimmsg }
begin
  OldLength := msglen;
  while msglen > 0 do
  begin
    C := msgbuf^[msglen];
    if (C = #13) or (C = #141) or (C = ' ') then
      Dec(msglen)
    else
      Break;
  end;
  if OldLength <> msglen then
  begin
    Inc(msglen);
    msgbuf^[msglen] := #13;
  end;
end;

{ Read msgfile and update SavedPauseMode. }
procedure readmsgfile(FileName: String; A, B: Boolean; var Ok: Boolean; var FirstLine: Integer);
var
  F: Text;  { File opened using FileName }
  Ch: Char;  { Data read from F }
  Line: String;  { Line from mci }
  SavedPauseMode: Byte;  { Saved pause mode for readmsgfile }
begin
  SavedPauseMode := pausemode;
  pausemode := 0;
  Assign(F, FileName);
  OpenFile(F, -1, 0);
  while (msglen < 65535) and not Eof(F) do
  begin
    Line := '';
    repeat
      Read(F, Ch);
      if (Ch <> #13) and (Ch <> #141) and (Ch <> #26) and (Ch <> #10) then
        Line := Line + Ch;
    until (Length(Line) = 255) or (Ch = #13) or (Ch = #141) or Eof(F);
    if A then Line := mci(Line);
    addtext(Line + #13);
    if B then sprint(Line);
  end;
  Close(F);
  stripkludges(False, 1, msgptr);
  trimmsg;
  countlines(Word(FirstLine));
  pausemode := SavedPauseMode;
  Ok := not msgempty;
end;

{ Edit copy recipients and update SavedName. }
procedure EditCopyRecipients;
var
  SavedName, SavedAddress: String;  { Saved name and saved address for EditCopyRecipients }
  SavedField: Byte;  { Saved field for EditCopyRecipients }
  Done, RecipientOK: Boolean;  { Done and recipient ok flag for EditCopyRecipients }
  Index, ShiftIndex: Byte;  { Index and shift index for EditCopyRecipients }
  Key: Char;  { Key for EditCopyRecipients }
begin
  SavedName := getsubfield(3, msgptr);
  SavedAddress := getsubfield(1, msgptr);
  SavedField := tostat;
  tostat := 10;
  Done := False;
  while not Done and not HangUp do
  begin
    if CopyRecipientCount > 0 then nl;
    for Index := 1 to CopyRecipientCount do
      sprint('`0E(' + cstrl(Index) + ') ' + CopyRecipients[Index].Name +
                     aonoff(CurrentMsgArea.mbtype = 2, ' (' + CopyRecipients[Index].Address + ')', ''));
    lpromptn(1270);
    onek(Key, LangStr(1271) + #13);
    if LangChar(1271, 1) = Key then
    begin
      if CopyRecipientCount = 20 then lprintn(1273)
      else
      begin
        RecipientOK := True;
        inputto('', '', RecipientOK);
        if RecipientOK then
        begin
          Inc(CopyRecipientCount);
          CopyRecipients[CopyRecipientCount].Name := getsubfield(3, msgptr);
          if CurrentMsgArea.mbtype = 2 then
            CopyRecipients[CopyRecipientCount].Address := getsubfield(1, msgptr);
        end;
      end;
    end
    else if LangChar(1271, 2) = Key then
    begin
      if iniq(LangStr(1272), Index, 1, CopyRecipientCount) then
      begin
        for ShiftIndex := Index to 19 do
          CopyRecipients[ShiftIndex] := CopyRecipients[Succ(Integer(ShiftIndex))];
        CopyRecipients[20].Name := '';
        Dec(CopyRecipientCount);
      end;
    end
    else if LangChar(1271, 3) = Key then Done := True;
  end;
  tostat := SavedField;
  if SavedName <> '' then setsubfield(3, SavedName, msgptr);
  if SavedAddress <> '' then setsubfield(1, SavedAddress, msgptr);
end;

{ Edit cross post areas and update SavedArea. }
procedure EditCrossPostAreas;
var
  Input: String[5];  { Input for EditCrossPostAreas }
  Found, Done: Boolean;  { Found and done flag for EditCrossPostAreas }
  SavedArea, Area, Index, ShiftIndex: Integer;  { Saved area, area, index and shift index for EditCrossPostAreas }
begin
  SavedArea := board;
  Done := False;
  while not Done and not HangUp do
  begin
    if CrossPostCount > 0 then nl;
    for Area := 1 to CrossPostCount do
      sprint('`0E' + CrossPostAreas[Area].Name + ' #' + cstrl(CrossPostAreas[Area].DisplayNumber));
    Input := '';
    inputmain(LangStr(1298), Input,
                   ['0'..'9', LangChar(1299, 2), LangChar(1299, 1)], 0, 5, 1, 0);
    if Input = LangChar(1299, 2) then Done := True
    else if Input = LangChar(1299, 1) then mbaselist(False, False)
    else if Input <> '' then
    begin
      Area := cmbase(False, value(Input));
      if (Area >= 0) and (Area < numboards) then
      begin
        Found := False;
        for Index := 1 to 10 do
          if CrossPostAreas[Index].AreaIndex = Area then
          begin
            Found := True;
            Break;
          end;
        if Found then
        begin
          for ShiftIndex := Index to 9 do
            CrossPostAreas[ShiftIndex] := CrossPostAreas[Succ(ShiftIndex)];
          CrossPostAreas[10].AreaIndex := -1;
          Dec(CrossPostCount);
        end
        else if CrossPostCount = 10 then lprintn(1308)
        else
        begin
          loadboard(Area);
          if (CurrentMsgArea.Anonymous <> 1) or (CurrentMsgArea.mbtype = 2) or (CurrentMsgArea.MBPost = 2) then
            lprintn(1307)
          else if Area <> SavedArea then
          begin
            Inc(CrossPostCount);
            CrossPostAreas[CrossPostCount].AreaIndex := Area;
            CrossPostAreas[CrossPostCount].DisplayNumber := value(Input);
            CrossPostAreas[CrossPostCount].Name := stripcolor(CurrentMsgArea.Name);
          end;
        end;
      end;
    end;
  end;
  loadboard(SavedArea);
end;

{ Update Area and LocalFile during AttachMessageFile. }
procedure AttachMessageFile;
var
  LocalFile, Attached, NoSpace: Boolean;  { Local file, attached and no space flag for AttachMessageFile }
  UploadPath: String[80];  { Upload path for AttachMessageFile }
  Reserved1: Byte;  { Reserved storage }
  LogName: String[80];  { Log name from substitute }
  Reserved2: Byte;  { Reserved storage }
  FileName: String[80];  { File name from bslash }
  ProtocolKey: Char;  { Protocol key for AttachMessageFile }
  Area: LongInt;  { Index into CrossPostAreas }
begin
  for Area := 1 to 10 do
    if CrossPostAreas[Area].AreaIndex <> -1 then
    begin
      lprintn(1297);
      Exit;
    end;
  if (jfileattach in PJamBuffer(msgptr)^.Header.Attribute) and (CurrentMsgArea.MBFormat = 2) then
  begin
    lprintn(1295);
    Exit;
  end;
  if spd = 'KB' then LocalFile := True
  else if so then LocalFile := pynq(LangStr(732), True)
  else LocalFile := False;
  Attached := False;
  FileName := '';
  if LocalFile then
  begin
    NodelistInputHelp := LangStr(1293);
    inputset(LangStr(1280), FileName, 40,
      ['!', '#'..'&', '(', ')', '-', '.', '0'..'9', ':', '@'..'Z', '\', '^', '_', '{', '}', '~']);
    if FileName <> '' then
    begin
      FileName := bslash(False, FileName);
      if not exist(FileName) then lprintn($504)
      else Attached := True;
    end;
    if (jfileattach in PJamBuffer(msgptr)^.Header.Attribute) or Attached then
      LocalFile := pynq(LangStr(1281), False)
    else LocalFile := False;
    if LocalFile then Include(PJamBuffer(msgptr)^.Header.Attribute, jkillfiles)
    else Exclude(PJamBuffer(msgptr)^.Header.Attribute, jkillfiles);
  end
  else
  begin
    inputset(LangStr(1280), FileName, 12,
      ['!', '#'..'&', '(', ')', '-', '.', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
    if FileName <> '' then
    begin
      if exist(Config.AttachPath + FileName) then lprintn(1283)
      else
      begin
        LocalFile := True;
        if exist(ConfigDir + '\FILE\' + FileName) then
        begin
          if pynq(LangStr(1282), True) then
          begin
            CopyFile(Attached, NoSpace, True, ConfigDir + '\FILE\' + FileName, Config.AttachPath + FileName);
            LocalFile := False;
          end
          else kill(ConfigDir + '\FILE\' + FileName);
        end;
        if LocalFile then
        begin
          ProtocolKey := ThisUser.DefProtocol;
          selectprotocol(False, ProtocolKey);
          if ProtocolKey = '!' then
          begin
            lprintn(1241);
            Exit;
          end;
          LoadProtocol(ProtocolKey);
          if Protocol.Batch then
          begin
            UploadPath := ConfigDir + '\FILE';
            LogName := substitute(Protocol.TempLog, '~PT', ConfigDir);
            kill(LogName);
          end
          else UploadPath := ConfigDir + '\FILE\' + FileName;
          lprintn(1286);
          execbatch(LocalFile, UploadPath, ProtocolKey, Area, Area);
          if exist(ConfigDir + '\FILE\' + FileName) then
          begin
            if Protocol.Batch then checkdszlog(True, LogName, FileName, ProtocolKey, LocalFile);
            if LocalFile then
              CopyFile(Attached, NoSpace, True, ConfigDir + '\FILE\' + FileName, Config.AttachPath + FileName);
          end
          else lprintn(1284);
        end;
      end;
      if Attached then Include(PJamBuffer(msgptr)^.Header.Attribute, jkillfiles);
    end;
  end;
  if Attached then
  begin
    lprintn(1285);
    addsubfield(9, FileName, msgptr);
    Include(PJamBuffer(msgptr)^.Header.Attribute, jfileattach);
  end;
end;

{ Update EditorDone and SaveRequested during inmsg. }
procedure inmsg(Anon, B2, B3: Boolean; L: LongInt; var UserNum: LongInt; var Ok: Boolean); { $679D }
var
  SavedArea, I, J, LineCount, Column, ExitCode: Integer;  { Saved area through exit code for inmsg }
  PostedMessage: LongInt;  { Posted message for inmsg }
  Key: Char;  { Key for inmsg }
  SoftBreak: String[2];  { Soft break for inmsg }
  Line, OtherLine: String;  { Line and other line for inmsg }
  LineStart, LineSize: LongInt;  { Line start and line size for inmsg }
  AllowCopies: Boolean;  { Allow copies flag for inmsg }
  EditorDone, SaveRequested, LineEditor, QuoteHeaderWritten: Boolean;  { Editor done, save requested, line editor and quote header written flag for inmsg }
  Reserved: array[1..5] of Byte; { original local slots }

  { Collect a replacement line from keyboard input. }
  procedure ReadReplacementLine(var Line: String);
  var
    I, SpaceAt, Column: Integer;  { I, space at and column for ReadReplacementLine }
    Key: Char;  { Key for ReadReplacementLine }
    Done: Boolean;  { Signals completion of the loop }
  begin
    Line := '';
    Column := 0;
    Done := False;
    while not Done and not HangUp do
    begin
      if PendingEditorInput <> '' then
      begin
        Key := PendingEditorInput[1];
        PendingEditorInput := Copy(PendingEditorInput, 2, 255);
      end
      else getkey(Key);
      case Key of
        #8, #127:
          begin
            I := Length(Line);
            if Column > 0 then
            begin
              sprompt(#8' '#8);
              Dec(Column);
            end;
            Line := Copy(Line, 1, I - 1);
          end;
        #9:
          begin
            I := 5 - Column mod 5;
            if I + Column > ThisUser.LineLen - 1 then Done := True
            else
              while I > 0 do
              begin
                Line := Line + ' ';
                sprompt(' ');
                Inc(Column);
                Dec(I);
              end;
          end;
        #13: Done := True;
        #23:
          if Column > 0 then
          begin
            I := Length(Line) + 1;
            repeat
              Dec(I);
              sprompt(#8' '#8);
              Dec(Column);
            until (I = 1) or (Line[I] = ' ');
            Line := Copy(Line, 1, I - 1);
          end;
        #24:
          begin
            while Column > 0 do
            begin
              sprompt(#8' '#8);
              Dec(Column);
            end;
            Line := '';
            Column := 0;
          end;
        #27, ' '..#255:
          begin
            if (Key = #27) and (mbansi in CurrentMsgArea.MStatus) then Key := #250;
            if (mb8bit in CurrentMsgArea.MStatus) and (Key in [#128..#140, #142..#255]) then Key := '*';
            if ((Column = ThisUser.LineLen - 1) or (Length(Line) = 158)) and (Key <> #0) then
            begin
              SpaceAt := 0;
              I := Length(Line);
              while (SpaceAt = 0) and (I > 0) do
                if Line[I] <> ' ' then Dec(I)
                else SpaceAt := I;
              if (SpaceAt > 1) and (Length(Line) > SpaceAt) and (Key <> ' ') then
              begin
                Line := Copy(Line, 1, SpaceAt - 1);
                for I := lenn(Line) + 1 to Column do sprompt(#8' '#8);
              end;
              Done := True;
            end
            else
            begin
              Line := Line + Key;
              sprompt(Key);
              Inc(Column);
            end;
          end;
      end;
    end;
    Line := rtrim(Line);
    nl;
  end;

  { Return Accepted after calling lpromptn. }
  function ConfirmAbort: Boolean;
  var
    Accepted: Boolean;  { Accepted from pynq }
  begin
    if Anon then
    begin
      lpromptn(1150);
      ConfirmAbort := False;
    end
    else
    begin
      Accepted := pynq(LangStr(1151), False);
      if Accepted then EditorDone := True;
      ConfirmAbort := Accepted;
    end;
  end;

  { Delete lines using findline. }
  procedure DeleteLines;
  var
    Reserved: Word;  { Reserved storage }
    FirstLine, LastLine: Integer;  { First line and last line for DeleteLines }
    EndAt: LongInt;  { End at for DeleteLines }
  begin
    if LineCount = 1 then lprintn(1152)
    else if inuq(LangStr(1153), FirstLine, 1, LineCount - 1) then
      if inuq(LangStr(1154), LastLine, FirstLine, LineCount - 1) then
        if (LastLine >= FirstLine) and (LastLine < LineCount) then
        begin
          findline(FirstLine, LineStart, LineSize);
          findline(LastLine, EndAt, LineSize);
          deletetext(LineStart, EndAt - LineStart + LineSize);
          countlines(Word(LineCount));
        end;
    nl;
  end;

  { Replace line text and update FindText. }
  procedure ReplaceLineText;
  var
    Position, LineNumber: Integer;  { Position and line number for ReplaceLineText }
    Reserved: Word;  { Reserved storage }
    FindText, Replacement: String[61];  { Find text and replacement for ReplaceLineText }
  begin
    FindText := '';
    Replacement := '';
    if LineCount = 1 then lprintn(1152)
    else if inuq(LangStr(1155), LineNumber, 1, LineCount - 1) then
    begin
      lprintn(1156);
      findline(LineNumber, LineStart, LineSize);
      Line := linetext(LineStart, LineSize);
      sprint(rtrim(Copy(Line, 1, Length(Line) - 1)));
      input(LangStr(1157), FindText, 60, 0, 0);
      if FindText <> '' then
      begin
        input(LangStr(1158), Replacement, 60, 0, 0);
        findline(LineNumber, LineStart, LineSize);
        Line := linetext(LineStart, LineSize);
        Position := Pos(FindText, Line);
        if Position = 0 then lprintn(1159)
        else
        begin
          deletetext(Position + LineStart - 1, Length(FindText));
          inserttext(Position + LineStart - 1, Replacement);
          getlinelen(LineStart, LineSize);
          lprintn(1160);
          Line := linetext(LineStart, LineSize);
          sprint(rtrim(Copy(Line, 1, Length(Line) - 1)));
        end;
      end;
    end;
    nl;
  end;

  { Insert line using findline. }
  procedure InsertLine;
  var
    Reserved1: Word;  { Reserved storage }
    LineNumber: Integer;  { Line number for InsertLine }
    Reserved2: Word;  { Reserved storage }
  begin
    if LineCount = 1 then lprintn(1152)
    else if msglen >= 65535 then lprintn(1161)
    else if inuq(LangStr(1162), LineNumber, 1, LineCount - 1) then
    begin
      findline(LineNumber, LineStart, LineSize);
      Line := linetext(LineStart, LineSize);
      Key := Line[Length(Line)];
      lprintn(1163);
      ReadReplacementLine(Line);
      inserttext(LineStart, Line + Key);
      Inc(LineCount);
    end;
    nl;
  end;

  { List lines and update LineNumber. }
  procedure ListLines(TailCount: Integer; TailOnly: Boolean);
  var
    LineNumber, StartAt, Count: LongInt;  { Line number, start at and count for ListLines }
    Numbered: Boolean;  { Numbered from pynq }
    Color: Byte;  { Color for ListLines }
  begin
    LineNumber := 1;
    if TailOnly then
    begin
      Numbered := False;
      if LineCount - TailCount > 0 then LineNumber := LineCount - TailCount;
    end
    else
    begin
      Numbered := pynq(LangStr(1164), False);
      nl;
    end;
    findline(LineNumber, StartAt, Count);
    clearparams;
    setparam(1, cstrl(LineCount - 1));
    if not TailOnly then lprintn($48D);
    abort := False;
    setc(CurrentMsgArea.Text_Color);
    if msglen <> 0 then
      while (StartAt <= msglen) and not abort do
      begin
        Color := TextAttr;
        getlinelen(StartAt, Count);
        Line := linetext(StartAt, Count);
        Line := Copy(Line, 1, Length(Line) - 1);
        if Numbered then
          print(rtrim('`0F' + cstrl(LineNumber) + ': ' +
            colorcode(Color) + mln(Line, ThisUser.LineLen - 6)))
        else print(rtrim(Line));
        Inc(LineNumber);
        Inc(StartAt, Count);
      end;
  end;

  { Insert quote and update PageSize. }
  procedure InsertQuote;
  var
    QuoteFile: Text;  { File opened using ConfigDir }
    ReservedLine: String[118]; { original local slot }
    Lines: array[1..9] of String[120];  { Lines table for InsertQuote }
    Header, Footer: String[120];  { Header and footer for InsertQuote }
    I, First, Last, PageSize, LinesRead: Integer;  { I, first, last, page size and lines read for InsertQuote }
    Choice: Char;  { Selected option }
    ReservedFlag: Boolean;  { Reserved storage }
    Done, ReadPage, EndOfQuote: Boolean;  { Done, read page and end of quote flag for InsertQuote }

    { Append quote line using addtext. }
    procedure AppendQuoteLine(S: String);
    begin
      if msglen <= 65535 then
      begin
        addtext(S + #13);
        Inc(LineCount);
      end;
    end;

    { Append quote header and update QuoteHeaderWritten. }
    procedure AppendQuoteHeader;
    begin
      if not QuoteHeaderWritten then
      begin
        AppendQuoteLine(Header);
        if Footer <> '' then AppendQuoteLine(Footer);
        AppendQuoteLine('');
        QuoteHeaderWritten := True;
      end;
    end;

    { Read quote line number and update Answer. }
    procedure ReadQuoteLineNumber(Prompt: Word; var Answer: Integer; Default: Integer);
    begin
      lpromptn(Prompt);
      onek(Choice, #13'123456789');
      if Choice = #13 then Answer := Default
      else Answer := Ord(Choice) - Ord('0');
    end;

    { Return Expanded. }
    function ExpandQuoteLine(S: String): String;
    var
      Expanded: String[120];  { Expanded from substitute }
    begin
      Expanded := S;
      Expanded := substitute(Expanded, '~QA', fromaddr(PJamBuffer(mheader)));
      Expanded := substitute(Expanded, '~QB', '`0E' + CurrentMsgArea.Name);
      Expanded := substitute(Expanded, '~QD', msgdate(mheader));
      Expanded := substitute(Expanded, '~QF', msgfrom(mheader, False));
      Expanded := substitute(Expanded, '~QM', FormatTimeStamp('%B', mheader^.Date));
      Expanded := substitute(Expanded, '~QS', msgsubj(mheader));
      Expanded := substitute(Expanded, '~QT', msgto(mheader, False));
      if Expanded <> '' then Expanded := Expanded + colorcode(CurrentMsgArea.Text_Color);
      ExpandQuoteLine := Expanded;
    end;

  begin
    if Config.QuickQuote then PageSize := 9
    else PageSize := 5;
    Assign(QuoteFile, ConfigDir + '\MSGTMP');
    OpenFile(QuoteFile, -1, 0);
    if IOResult = 0 then
    begin
      Done := False;
      ReadPage := True;
      EndOfQuote := False;
      Header := '';
      Footer := '';
      if LangStr(1093) <> '' then
      begin
        Header := ExpandQuoteLine(LangStr(1093));
        Footer := ExpandQuoteLine(LangStr(1094));
      end;
      while not Done and not HangUp and not EndOfQuote do
      begin
        if ReadPage then
        begin
          LinesRead := 0;
          I := 1;
          while not EndOfQuote and (I <= PageSize) do
          begin
            ReadLn(QuoteFile, Lines[I]);
            if (IOResult <> 0) or Eof(QuoteFile) then EndOfQuote := True;
            Inc(I);
          end;
          LinesRead := I - 1;
        end;
        nl;
        for I := 1 to LinesRead do
          sprint('`0F' + cstrl(I) + ': ' +
                         colorcode(CurrentMsgArea.Quote_Color) + Lines[I]);
        ReadPage := False;
        clearparams;
        setparam(3, cstrl(LinesRead));
        if Config.QuickQuote then
        begin
          lpromptn(1198);
          onek(Choice, #13'123456789' + LangChar(1199, 1));
          if LangChar(1199, 1) = Choice then Done := True
          else if Choice = #13 then ReadPage := True
          else
          begin
            First := Ord(Choice) - Ord('0');
            if (First >= 1) and (First <= LinesRead) then
            begin
              setparam(4, cstrl(First));
              if First = LinesRead then Last := LinesRead
              else ReadQuoteLineNumber(1171, Last, LinesRead);
              if (Last >= First) and (Last <= LinesRead) then
              begin
                AppendQuoteHeader;
                for I := First to Last do AppendQuoteLine(Lines[I]);
                Done := True;
                ReadPage := True;
              end;
            end;
            if not ReadPage then lprintn($47D);
          end;
        end
        else
        begin
          lpromptn(1166);
          onek(Choice, LangStr(1167) + #13);
          if LangChar(1167, 7) = Choice then Done := True
          else if (Choice = #13) or (LangChar($48F, 6) = Choice) then ReadPage := True
          else if LangChar(1167, 1) = Choice then
          begin
            AppendQuoteHeader;
            for I := 1 to LinesRead do AppendQuoteLine(Lines[I]);
            ReadPage := True;
          end
          else if LangChar(1167, 2) = Choice then
          begin
            ReadQuoteLineNumber(1168, First, 1);
            if (First >= 1) and (First <= LinesRead) then
            begin
              AppendQuoteHeader;
              for I := First to LinesRead do AppendQuoteLine(Lines[I]);
              ReadPage := True;
            end
            else lprintn(1149);
          end
          else if LangChar(1167, 3) = Choice then
          begin
            ReadQuoteLineNumber(1169, Last, LinesRead);
            if (Last >= 1) and (Last <= LinesRead) then
            begin
              AppendQuoteHeader;
              for I := 1 to Last do AppendQuoteLine(Lines[I]);
              ReadPage := True;
            end
            else lprintn(1149);
          end
          else if LangChar(1167, 4) = Choice then
          begin
            ReadQuoteLineNumber(1170, First, 1);
            if (First >= 1) and (First <= LinesRead) then
            begin
              setparam(4, cstrl(First));
              ReadQuoteLineNumber(1171, Last, LinesRead);
              if (Last >= First) and (Last <= LinesRead) then
              begin
                AppendQuoteHeader;
                for I := First to Last do AppendQuoteLine(Lines[I]);
                ReadPage := True;
              end;
            end;
            if not ReadPage then lprintn($47D);
          end
          else if LangChar(1167, 5) = Choice then
          begin
            ReadQuoteLineNumber(1172, I, 0);
            if (I >= 1) and (I <= LinesRead) then
            begin
              AppendQuoteHeader;
              AppendQuoteLine(Lines[I]);
              ReadPage := True;
            end
            else lprintn(1149);
          end;
        end;
      end;
      Close(QuoteFile);
    end;
  end;

  { Edit line using findline. }
  procedure EditLine;
  var
    LineNumber: Integer;  { Line number for EditLine }
    LineBreak: Char;  { Line break for EditLine }
  begin
    if LineCount = 1 then lprintn(1152)
    else if inuq(LangStr(1173), LineNumber, 1, LineCount - 1) then
    begin
      findline(LineNumber, LineStart, LineSize);
      Line := linetext(LineStart, LineSize);
      LineBreak := Line[Length(Line)];
      lprintn(1156);
      sprint(rtrim(Copy(Line, 1, Length(Line) - 1)));
      lprintn(1163);
      ReadReplacementLine(Line);
      deletetext(LineStart, LineSize);
      inserttext(LineStart, Line + LineBreak);
    end;
    nl;
  end;

  { Return SaveRequested. }
  function ConfirmSave: Boolean;
  begin
    if msgempty then lprintn(1174)
    else if pynq(LangStr(1175), True) then
    begin
      EditorDone := True;
      SaveRequested := True;
    end;
    ConfirmSave := SaveRequested;
  end;

  { Change recipient and update RecipientOK. }
  procedure ChangeRecipient;
  var
    RecipientOK: Boolean;  { Recipient ok flag for ChangeRecipient }
  begin
    if Anon then lpromptn(1148)
    else
    begin
      RecipientOK := True;
      inputto(msgto(msgptr, False), toaddr(msgptr), RecipientOK);
      ptl(msgsubj(msgptr), False, RecipientOK);
      nl;
    end;
    lprintn(1090);
  end;

  { Import local file and update Line. }
  procedure ImportLocalFile;
  var
    Reserved: Word;  { Reserved storage }
    Loaded: Boolean;  { Loaded flag for ImportLocalFile }
    ReservedText: String;  { Reserved storage }
  begin
    Line := OtherLine;
    inputset(LangStr(1176), Line, 40,
      ['!', '#'..'&', '(', ')', '-', '.', '0'..'9', ':', '@'..'Z', '\', '^', '_', '{', '}', '~']);
    if Line <> '' then Line := bslash(False, Line);
    if (Line = '') or not exist(Line) then lprintn($499)
    else
    begin
      OtherLine := Line;
      readmsgfile(OtherLine, False, True, Loaded, LineCount);
    end;
  end;

  { Edit netmail flags and update Prompt. }
  procedure EditNetmailFlags;
  var
    Choice: Char;  { Selected option }
    Reserved: Byte;  { Reserved storage }
    Prompt: Word;
    Done: Boolean;  { Signals completion of the loop }

    { Call Exclude and Include for EditNetmailFlags. }
    procedure Toggle(Flag: JamMsgAttr);
    begin
      if Flag in PJamBuffer(msgptr)^.Header.Attribute then
        Exclude(PJamBuffer(msgptr)^.Header.Attribute, Flag)
      else Include(PJamBuffer(msgptr)^.Header.Attribute, Flag);
    end;

  begin
    Done := False;
    while not Done and not HangUp do
    begin
      clearparams;
      setparam(1, msgattrs(msgptr));
      with PJamBuffer(msgptr)^.Header do
      begin
        lprintn(1178);
        lpromptn(1179);
        onek(Choice, LangStr(1185) + #13);
        if Choice = #13 then Done := True
        else if LangChar(1185, 1) = Choice then
          for Prompt := 1180 to 1184 do lprintn(Prompt)
        else if LangChar(1185, 2) = Choice then Toggle(jcrash)
        else if LangChar(1185, 3) = Choice then Toggle(jdirect)
        else if LangChar(1185, 4) = Choice then
        begin
          Toggle(jkillfiles);
          if jkillfiles in Attribute then Exclude(Attribute, jtruncfiles);
        end
        else if LangChar(1185, 5) = Choice then Toggle(jfilereq)
        else if LangChar(1185, 6) = Choice then Toggle(jhold)
        else if LangChar(1185, 7) = Choice then Toggle(jimmediate)
        else if LangChar(1185, 8) = Choice then Toggle(jkillsent)
        else if LangChar(1186, 9) = Choice then
        begin
          if CurrentMsgArea.MBPost <> 1 then Toggle(jprivate);
        end
        else if LangChar(1186, 10) = Choice then
        begin
          Toggle(jtruncfiles);
          if jtruncfiles in Attribute then Exclude(Attribute, jkillfiles);
        end;
      end;
    end;
    nl;
  end;

  { Edit menu and update ReturnedToEntry. }
  procedure EditMenu;
  var
    Reserved: Boolean;  { Reserved storage }
    Done, ReturnedToEntry: Boolean;  { Done and returned to entry flag for EditMenu }
    Choice: Char;  { Selected option }
    Prompt: Word;
  begin
    Done := False;
    ReturnedToEntry := False;
    while not Done and not HangUp do
    begin
      lpromptn(1186);
      onek(Choice, LangStr(1193));
      if not HangUp then
        if LangChar(1193, 1) = Choice then
          for Prompt := 1187 to 1192 do lprintn(Prompt)
        else if LangChar(1193, 2) = Choice then
        begin
          if ConfirmAbort then Done := True
          else nl;
        end
        else if (Choice = #13) or (LangChar($4A9, 3) = Choice) then
        begin
          nl;
          lprintn(1090);
          editorheader(ThisUser.LineLen);
          ListLines(5, True);
          Done := True;
          ReturnedToEntry := True;
        end
        else if LangChar(1193, 4) = Choice then DeleteLines
        else if LangChar(1193, 5) = Choice then ReplaceLineText
        else if LangChar(1193, 6) = Choice then InsertLine
        else if LangChar(1193, 7) = Choice then
        begin
          ListLines(0, False);
          nl;
        end
        else if LangChar(1193, 8) = Choice then
        begin
          if CurrentMsgArea.mbtype <> 2 then lprintn(1197)
          else if nlexists then
          begin
            nlsearch('');
            nl;
          end
          else lprintn(1196);
        end
        else if LangChar(1193, 9) = Choice then EditLine
        else if LangChar(1193, 10) = Choice then
        begin
          if ConfirmSave then Done := True
          else nl;
        end
        else if LangChar(1193, 11) = Choice then ChangeRecipient
        else if LangChar(1193, 12) = Choice then
          if CurrentMsgArea.mbtype <> 2 then lprintn(1197)
          else if not cso then
          begin
            nl;
            lprintn(1194);
            nl;
          end
          else EditNetmailFlags;
    end;
  end;

  { Access MSG_UL.TXT in inmsg. }
  procedure SlashMenu;
  var
    Prompt: Integer;
    ProtocolKey, Choice: Char;  { Protocol key and choice for SlashMenu }
    Done, Uploaded: Boolean;  { Done and uploaded flag for SlashMenu }
    Search: SearchRec;  { Working SearchRec record }
    LogName, UploadName: String;  { Log name and upload name for SlashMenu }
    TransferTime: LongInt;  { Transfer time for SlashMenu }
  begin
    repeat
      Done := True;
      lpromptn(1200);
      repeat
        getkey(Choice);
        Choice := UpCase(Choice);
      until (Pos(Choice, LangStr($4BD) + #13) <> 0) or HangUp;
      setc(CurrentMsgArea.Text_Color);
      for Prompt := 1 to lenn(LangStr(1200)) do sprompt(#8' '#8);
      if not HangUp then
        if LangChar(1213, 1) = Choice then
        begin
          for Prompt := 1201 to 1212 do lprintn(Prompt);
          Done := False;
        end
        else if LangChar(1213, 2) = Choice then
        begin
          if not ConfirmAbort then lprintn($442);
        end
        else if LangChar(1213, 3) = Choice then
        begin
          if pynq(LangStr(1215), False) then
          begin
            msglen := 0;
            LineCount := 1;
            QuoteHeaderWritten := False;
            lprintn(1216);
            editorheader(ThisUser.LineLen);
          end
          else lprintn(1090);
        end
        else if LangChar(1213, 4) = Choice then EditMenu
        else if LangChar(1213, 6) = Choice then
        begin
          if not cso then lprintn($4AA)
          else if msglen >= 65535 then lprintn(1161)
          else ImportLocalFile;
        end
        else if LangChar(1213, 7) = Choice then ListLines(0, False)
        else if LangChar(1213, 8) = Choice then
        begin
          if CurrentMsgArea.mbtype <> 2 then lprintn(1197)
          else if nlexists then
          begin
            nlsearch('');
            nl;
          end
          else lprintn(1196);
        end
        else if LangChar(1213, 9) = Choice then
        begin
          if not exist(ConfigDir + '\MSGTMP') then lprintn($4C1)
          else
          begin
            InsertQuote;
            nl;
            lprintn(1090);
            editorheader(ThisUser.LineLen);
            ListLines(10, True);
          end;
        end
        else if LangChar(1213, 10) = Choice then
        begin
          if not ConfirmSave then lprintn($442);
        end
        else if LangChar(1213, 11) = Choice then ChangeRecipient
        else if LangChar(1213, 12) = Choice then
        begin
          if not Config.MsgUploads then lprintn($4AB)
          else if msglen >= 65535 then lprintn(1161)
          else if spd <> 'KB' then
          begin
            ProtocolKey := ThisUser.DefProtocol;
            selectprotocol(False, ProtocolKey);
            if ProtocolKey = '!' then
            begin
              lprintn(1241);
              Exit;
            end;
            LoadProtocol(ProtocolKey);
            if Protocol.Batch then
            begin
              UploadName := ConfigDir + '\FILE';
              LogName := substitute(Protocol.TempLog, '~PT', ConfigDir);
              kill(LogName);
            end
            else UploadName := ConfigDir + '\FILE\MSG_UL.TXT';
            lprintn(1240);
            purgedir(ConfigDir + '\FILE\', '*.*');
            execbatch(Uploaded, UploadName, ProtocolKey, TransferTime, TransferTime);
            FindFirst(ConfigDir + '\FILE\*.*', Dos.Archive, Search);
            while DosError = 0 do
            begin
              if Protocol.Batch then checkdszlog(True, LogName, Search.Name, ProtocolKey, Uploaded);
              if Uploaded then
                readmsgfile(ConfigDir + '\FILE\' + Search.Name, False, True, Uploaded, LineCount);
              kill(ConfigDir + '\FILE' + Search.Name);
              FindNext(Search);
            end;
            if not Uploaded then lprintn($4DA);
          end;
        end
        else if LangChar(1213, 13) = Choice then
          if CurrentMsgArea.mbtype <> 2 then lprintn(1197)
          else if not cso then
          begin
            nl;
            lprintn(1194);
            nl;
          end
          else
          begin
            EditNetmailFlags;
            nl;
            lprintn(1090);
            editorheader(ThisUser.LineLen);
            ListLines(10, True);
          end;
    until Done or HangUp;
    if HangUp then EditorDone := True;
    Column := 0;
  end;
begin
  if Ok then
  begin
    EditorDone := False;
    SaveRequested := False;
    QuoteHeaderWritten := False;
    LineEditor := False;
    OtherLine := CurrentMsgArea.FileName + '.TXT';
    CrossPostCount := 0;
    CopyRecipientCount := 0;
    for I := 1 to 10 do CrossPostAreas[I].AreaIndex := -1;
    FillChar(CopyRecipients, SizeOf(CopyRecipients), 0);
    if B2 then
    begin
      lprintn(1220);
      doquote;
    end;
    writemsginf;
    if okansi and (Config.FSECmd <> '') and not Anon then
    begin
      LineEditor := True;
      case ThisUser.FSEType of
        1: LineEditor := False;
        2: LineEditor := not pynq(LangStr($4C5), False);
      end;
    end
    else LineEditor := True;
    FillChar(msgbuf^, 65535, 0);
    msglen := 0;
    LineCount := 1;
    if not LineEditor and not HangUp then
    begin
      ExitCode := -1;
      Line := expandcmd(Config.FSECmd);
      case Config.FSEDoorType of
        1: write_door_sys(mbrealname in CurrentMsgArea.MStatus);
        2: write_dorinfo1_def(mbrealname in CurrentMsgArea.MStatus);
        3: write_chain_txt(mbrealname in CurrentMsgArea.MStatus);
        4: write_pcboard_sys(mbrealname in CurrentMsgArea.MStatus);
      end;
      shelldos(False, Config.SwapOnFSE, Line, '', 'Executing full-screen editor . . . ', ExitCode);
      if ExitCode < 0 then
      begin
        lprintn(1219);
        LineEditor := True;
      end
      else if (ExitCode = 0) and exist(ConfigDir + '\MSGTMP') then
      begin
        readmsgfile(ConfigDir + '\MSGTMP', False, False, SaveRequested, LineCount);
        if SaveRequested then
        begin
          if Config.CheckFSESave then SaveRequested := pynq(LangStr(1175), True)
          else SaveRequested := True;
        end
        else
        begin
          lprintn(1222);
          SaveRequested := False;
        end;
      end
      else lprintn(1223);
      if not SaveRequested then Ok := False;
    end;
    if LineEditor then
    begin
      lprintn(1091);
      lprintn(1092);
      editorheader(ThisUser.LineLen);
      setc(CurrentMsgArea.Text_Color);
      Column := 0;
      PendingEditorInput := '';
      Ok := False;
      SoftBreak := ' '#141;
      if mbinternet in CurrentMsgArea.MStatus then SoftBreak := #13;
      while not EditorDone and not HangUp do
      begin
        if msglen >= 65535 then
        begin
          nl;
          lprintn(1161);
          nl;
          EditMenu;
          Key := #0;
        end
        else if PendingEditorInput <> '' then
        begin
          Key := PendingEditorInput[1];
          PendingEditorInput := Copy(PendingEditorInput, 2, 255);
        end
        else getkey(Key);
        if (Key = '/') and (Column = 0) then
        begin
          SlashMenu;
          tleft;
          Key := #0;
        end;
        if (Key = #27) and (mbansi in CurrentMsgArea.MStatus) then Key := #250;
        if (mb8bit in CurrentMsgArea.MStatus) and (Key in [#128..#255]) then Key := '*';
        case Key of
          #13:
            begin
              nl;
              Inc(msglen);
              msgbuf^[msglen] := #13;
              Inc(LineCount);
              Column := 0;
              tleft;
            end;
          #8, #127:
            if msglen > 0 then
              if (Column = 0) and (LineCount > 1) then
              begin
                Dec(LineCount);
                setparam(1, cstrl(LineCount));
                lprintn(1230);
                if msgbuf^[msglen] = #141 then Dec(msglen);
                Dec(msglen);
                findline(LineCount, LineStart, LineSize);
                Line := linetext(LineStart, LineSize);
                sprompt(Line);
                Column := lenn(Line);
              end
              else
              begin
                if Column > 0 then
                begin
                  sprompt(#8' '#8);
                  Dec(Column);
                end;
                Dec(msglen);
              end;
          #9:
            begin
              I := 5 - Column mod 5;
              if I + Column > ThisUser.LineLen - 1 then
              begin
                nl;
                while (msgbuf^[msglen] = ' ') and (msglen > 0) do Dec(msglen);
                for I := 1 to Length(SoftBreak) do
                begin
                  Inc(msglen);
                  msgbuf^[msglen] := SoftBreak[I];
                end;
                Inc(LineCount);
                Column := 0;
                tleft;
              end
              else
                while I > 0 do
                begin
                  Inc(msglen);
                  msgbuf^[msglen] := ' ';
                  sprompt(' ');
                  Inc(Column);
                  Dec(I);
                end;
            end;
          #16:
            begin
              getkey(Key);
              Key := UpCase(Key);
              if Column = 0 then
              begin
                if Key = 'C' then
                begin
                  addtext('`#(');
                  findline(LineCount - 1, LineStart, LineSize);
                  if LineStart > 0 then
                    if msgbuf^[LineStart + LineSize] = #141 then msgbuf^[LineStart + LineSize] := #13;
                  sprompt('`0F/C:`07');
                  Column := 3;
                end;
                if Key = 'T' then
                begin
                  addtext('`#[');
                  findline(LineCount - 1, LineStart, LineSize);
                  if LineStart > 0 then
                    if msgbuf^[LineStart + LineSize] = #141 then msgbuf^[LineStart + LineSize] := #13;
                  sprompt('`0F/C:`07');
                  Column := 3;
                end;
                if Key = '/' then
                begin
                  Inc(msglen);
                  msgbuf^[msglen] := '/';
                  sprompt('/');
                  Column := 1;
                end;
              end;
            end;
          #23:
            if Column > 0 then
            begin
              while (msglen > 0) and (msgbuf^[msglen] = ' ') do
              begin
                sprompt(#8' '#8);
                Dec(msglen);
                Dec(Column);
              end;
              I := msglen;
              while (msglen > 0) and (msgbuf^[msglen] <> #13) and
                    (msgbuf^[msglen] <> #141) and (msgbuf^[msglen] <> ' ') do Dec(msglen);
              Line[0] := Chr(I - msglen);
              Move(msgbuf^[msglen], Line[1], I - msglen);
              for I := 1 to lenn(Line) do
              begin
                sprompt(#8' '#8);
                Dec(Column);
              end;
              while (msglen > 0) and (msgbuf^[msglen] = ' ') do
              begin
                sprompt(#8' '#8);
                Dec(msglen);
                Dec(Column);
              end;
            end;
          #24:
            begin
              while Column > 0 do
              begin
                sprompt(#8' '#8);
                Dec(Column);
              end;
              while (msglen > 0) and (msgbuf^[msglen] <> #13) and
                    (msgbuf^[msglen] <> #141) do Dec(msglen);
              Column := 0;
              tleft;
            end;
          #26:
            begin
              if Column <> 0 then
              begin
                nl;
                Inc(msglen);
                msgbuf^[msglen] := #13;
                Inc(LineCount);
                Column := 0;
              end;
              if not ConfirmSave then lprintn($442);
            end;
          ' '..#255, #22, #27:
            if Column = ThisUser.LineLen - 1 then
            begin
              J := 0;
              I := msglen;
              while (J = 0) and (I > 0) and (msgbuf^[I] <> #13) and (msgbuf^[I] <> #141) do
                if msgbuf^[I] <> ' ' then Dec(I)
                else J := I;
              if (J > 0) and (Key <> ' ') then
              begin
                for I := 1 to lenn(linetext(J + 1, msglen - J)) do sprompt(#8' '#8);
                deletetext(J, 1);
                inserttext(J, SoftBreak);
              end
              else addtext(SoftBreak);
              Inc(msglen);
              msgbuf^[msglen] := Key;
              Inc(LineCount);
              while (msglen > 0) and (msgbuf^[msglen] <> #13) and
                    (msgbuf^[msglen] <> #141) and (msgbuf^[msglen] = ' ') do Dec(msglen);
              nl;
              findline(LineCount, LineStart, LineSize);
              Line := linetext(LineStart, LineSize);
              sprompt(Line);
              Column := lenn(Line);
              tleft;
            end
            else
            begin
              Inc(msglen);
              msgbuf^[msglen] := Key;
              sprompt(Key);
              Inc(Column);
            end;
        end;
      end;
    end;
    if SaveRequested then
    begin
      if (CurrentMsgArea.mbtype = 2) and aacs(Config.CReq) then
        if pynq(LangStr(1231), False) then
          Include(PJamBuffer(msgptr)^.Header.Attribute, jconfirmreq);
      doanon;
      { Reuse the editor flags for attachment and cross-post availability. }
      AllowCopies := ((board = 0) or (CurrentMsgArea.mbtype = 2)) and aacs(Config.CCMail);
      QuoteHeaderWritten := (mbfattach in CurrentMsgArea.MStatus) and
        (((CurrentMsgArea.mbtype = 1) and aacs(Config.FileAttach)) or
         ((CurrentMsgArea.mbtype = 2) and aacs(Config.FileAttachNet)));
      LineEditor := (CurrentMsgArea.Anonymous = 1) and (CurrentMsgArea.MBPost <> 2) and
                    (CurrentMsgArea.mbtype <> 2) and aacs(Config.CrossPost);
      if AllowCopies or QuoteHeaderWritten or LineEditor then
        repeat
          if AllowCopies then lprintn(1243)
          else lprintn(1232);
          for I := 1 to CopyRecipientCount do
          begin
            if CopyRecipients[I].Name = '' then Break;
            sprint('        ' + CopyRecipients[I].Name +
                           aonoff(CurrentMsgArea.mbtype = 2, ' (' + CopyRecipients[I].Address + ')', ''));
          end;
          if QuoteHeaderWritten then lprintn(1244)
          else lprintn(1233);
          showattach(msgptr, False, -8);
          if LineEditor then lprintn(1245)
          else lprintn(1234);
          for I := 1 to CrossPostCount do
          begin
            if CrossPostAreas[I].AreaIndex = -1 then Break;
            sprint('        ' + CrossPostAreas[I].Name + ' #' + cstrl(CrossPostAreas[I].DisplayNumber));
          end;
          lpromptn(1246);
          onek(Key, LangStr(1247) + #13);
          if LangChar(1247, 1) = Key then
            if AllowCopies and (CrossPostCount = 0) then EditCopyRecipients
            else lprintn(1248);
          if LangChar(1247, 2) = Key then
            if QuoteHeaderWritten and (CrossPostCount = 0) then AttachMessageFile
            else lprintn(1248);
          if LangChar(1247, 3) = Key then
            if LineEditor and (CopyRecipientCount = 0) then EditCrossPostAreas
            else lprintn(1248);
          if LangChar(1247, 4) = Key then
          begin
            CrossPostCount := 0;
            CopyRecipientCount := 0;
          end;
        until HangUp or (Key = #13);
      nl;
      for I := CrossPostCount downto 1 do
      begin
        if I = CrossPostCount then inserttext(1, #13);
        if I = 1 then
          inserttext(1, ' * Original message posted in area ' + CurrentMsgArea.Name + #13 +
                            ' * Cross posted to area ' + CrossPostAreas[I].Name + #13)
        else inserttext(1, '                        ' + CrossPostAreas[I].Name + #13);
      end;
      Line := ' * Carbon copies sent to ';
      J := 1;
      for I := 1 to CopyRecipientCount do
      begin
        OtherLine := Line + aonoff(I <> 1, ', ', '') + CopyRecipients[I].Name;
        if Length(OtherLine) > 78 then
        begin
          inserttext(J, Line + #13);
          Inc(J, Length(Line) + 1);
          Line := '            ' + CopyRecipients[I].Name;
        end
        else Line := OtherLine;
        if I = CopyRecipientCount then
        begin
          inserttext(J, Line + #13 + #13);
          inserttext(1, ' * Original message to ' + msgto(msgptr, CurrentMsgArea.mbtype = 2) + #13);
        end;
      end;
      lpromptn(1235);
      saveit(True, False);
      newmix(-1, PostedMessage);
      if B3 and (L <> 0) then linkreply(L, PostedMessage);
      MsgMaxMsgs(L, PostedMessage);
      for I := 1 to lenn(LangStr(1235)) do
      begin
        sprompt('<');
        Delay(20);
        sprompt(#8' '#8#8);
      end;
      sprompt('*');
      Delay(20);
      sprompt(#8' '#8);
      setparam(1, cstrl(PostedMessage));
      lprintn(1236);
      Ok := True;
      SavedArea := board;
      for I := 1 to CrossPostCount do
      begin
        initbrd(CrossPostAreas[I].AreaIndex);
        msglen := MessageTextLength;
        saveit(True, False);
        newmix(-1, LineSize);
        setparam(1, cstrl(LineSize));
        lprintn(1237);
      end;
      loadboard(SavedArea);
      for I := 1 to CopyRecipientCount do
      begin
        msglen := MessageTextLength;
        setsubfield(3, CopyRecipients[I].Name, msgptr);
        if CurrentMsgArea.mbtype = 2 then setsubfield(1, CopyRecipients[I].Address, msgptr);
        saveit(True, False);
        newmix(-1, LineSize);
        setparam(1, cstrl(LineSize));
        setparam(2, msgto(msgptr, CurrentMsgArea.mbtype = 2));
        lprintn(1274);
      end;
      MsgMaxMsgs(UserNum, PostedMessage);
    end;
    killmsgtmp;
    fwdarea := -1;
    fwdnum := -1;
  end;
end;

end.
