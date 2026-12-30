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
    Name: String[36];
    Address: String[25];
  end;
  CrossPostArea = packed record
    DisplayNumber, AreaIndex: Integer;
    Name: String[36];
  end;

procedure EditCopyRecipients;
procedure EditCrossPostAreas;
procedure AttachMessageFile;

var
  { Public for DGROUP address matching. }
  PendingEditorInput: String[50];
  MessageTextLength: LongInt;
  CrossPostCount, CopyRecipientCount: Byte;
  CrossPostAreas: array[1..10] of CrossPostArea;
  CopyRecipients: array[1..20] of CopyRecipient;

implementation

uses
  FILETAG, Common3, DosFile, MsgKludg, Logon2, Misc1, Nodelist, MsgBase,
  File1, FileUtil, FileCopy, ProtList, Crt, Dos, Doors;

procedure newmsg(B: Boolean; var Ok: Boolean);
var
  ReplyID: String[50];
begin
  Ok := True;
  if Config.MinSpaceForPost > freek(exdrv(CurrentMsgArea.MsgPath)) then
  begin
    lprintn($447);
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

procedure ptl(S: String; B: Boolean; var Ok: Boolean);

  procedure PromptSubject(Prompt: String);
  var
    NewSubject: String;
  begin
    Ok := False;
    NodelistInputHelp := LangStr($448);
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
         lprintn($449);
       end;
    8: begin
         if B then
           if allcaps(Copy(S, 1, 3)) <> 'RE:' then
             S := 'Re: ' + S;
         setparam(1, S);
         PromptSubject(LangStr($44A));
       end;
    10: PromptSubject(LangStr($44B));
  end;
  if Ok then
    setsubfield(6, S, msgptr);
end;

procedure checkprivate(var Ok: Boolean);
var
  Recipient: String[120];
begin
  if not Ok then Exit;
  if CurrentMsgArea.MBPost <> 3 then Exit;
  if (not aacs(Config.normprivpost)) or (rpostpvt in ThisUser.AC) then Exit;
  Recipient := msgto(msgptr, False);
  if (allcaps(Recipient) = 'ALL') or (Recipient = '') then Exit;
  if pynq(LangStr($467), False) then
    Include(PJamBuffer(msgptr)^.Header.Attribute, jprivate)
  else
    Exclude(PJamBuffer(msgptr)^.Header.Attribute, jprivate);
end;

procedure getorigin;
var
  Address: String[120];
  Zone, Net, Ignored: Word;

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

procedure inputto(S: String; T: String; var Ok: Boolean);
var
  Interactive, AddressFound, LookupAvailable: Boolean;
  Zone, Net, Node, Point: Word;

  procedure FollowMailbox(var Name: String);
  var
    UserNum: LongInt;
    Done: Boolean;
    Hops: Byte;
  begin
    UserNum := searchuser(Name, False);
    if UserNum = CurrentUserNum then MailRecipient := ThisUser
    else
    begin
      OpenFile(UserFile, $40, SizeOf(UserRec));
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
        lprintn($452);
        Done := True;
        Ok := False;
      end
      else if MailRecipient.Mailbox = '' then Done := True
      else if allcaps(MailRecipient.Mailbox) = 'CLOSED' then
      begin
        if Hops = 0 then nl;
        lprintn($453);
        Done := True;
        Ok := False;
      end
      else
      begin
        if Hops = 0 then nl;
        if Hops = 5 then
        begin
          lprintn($454);
          Ok := False;
          Done := True;
        end
        else
        begin
          Inc(Hops);
          setparam(1, MailRecipient.Mailbox);
          lprintn($455);
          Name := MailRecipient.Mailbox;
          UserNum := searchuser(Name, False);
          if UserNum = CurrentUserNum then MailRecipient := ThisUser
          else if UserNum >= 0 then
          begin
            OpenFile(UserFile, $40, SizeOf(UserRec));
            Seek(UserFile, UserNum);
            Read(UserFile, MailRecipient);
            Close(UserFile);
          end
          else
          begin
            lprintn($456);
            Ok := False;
            Done := True;
          end;
        end;
      end;
  end;

  procedure PromptRecipient(Prompt: String);
  var
    Name: String[36];
    Flags: Integer;
    UserNum: LongInt;
    Done: Boolean;
  begin
    repeat
      NodelistInputHelp := LangStr($448);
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
            OpenFile(UserFile, $40, SizeOf(UserRec));
            Seek(UserFile, UserNum);
            Read(UserFile, MailRecipient);
            Close(UserFile);
          end;
          if lockedout in MailRecipient.Status then UserNum := -1;
        end;
        if UserNum >= 0 then FollowMailbox(Name)
        else lprintn($451);
      end;
      S := Name;
    end
    else if tostat <> 10 then Ok := True;
  end;

  procedure PromptAddress(Prompt: String);
  var
    Address: String[36];
    Reserved: String[53]; { preserves the original editor stack frame }
  begin
    Ok := False;
    NodelistInputHelp := LangStr($448);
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
        lpromptn($45C);
        Ok := nodeexists(Zone, Net, Node);
        setparam(1, addrstr(NodelistZone, NodelistEntry.Net, NodelistEntry.Node, Point));
        if Ok then
        begin
          lprintn($45F);
          if (ThisUser.Debit + NodelistRecord.Cost > ThisUser.Credit) and
             (NodelistRecord.Cost <> 0) and not (mbnocredit in CurrentMsgArea.MStatus) then
          begin
            lprintn($460);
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
          lprintn($45E);
          if cso then
            if pynq(LangStr($461), True) then
            begin
              T := addrstr(NodelistZone, NodelistEntry.Net, NodelistEntry.Node, Point);
              Ok := True;
              AddressFound := True;
            end;
        end;
      end
      else lprintn($462);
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
         lprintn($44D);
       end;
    8: begin
         setparam(1, S);
         if (CurrentMsgArea.mbtype = 2) and (mbinternet in CurrentMsgArea.MStatus) then
           PromptRecipient(LangStr($466))
         else PromptRecipient(LangStr($44E));
       end;
    10: if Config.EmailList and (CurrentMsgArea.mbtype = 1) then PromptRecipient(LangStr($44F))
        else if (CurrentMsgArea.mbtype = 2) and (mbinternet in CurrentMsgArea.MStatus) then PromptRecipient(LangStr($468))
        else PromptRecipient(LangStr($450));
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
        if pynq(LangStr($458), False) then nlsearch('');
    AddressFound := False;
    case tostat of
      11: AddressFound := True;
      9: begin
           setparam(1, T);
           lprintn($459);
           AddressFound := True;
         end;
      8: begin
           setparam(1, T);
           PromptAddress(LangStr($45A));
         end;
      10: if mbinternet in CurrentMsgArea.MStatus then PromptAddress(LangStr($469))
          else PromptAddress(LangStr($45B));
    end;
    if LookupAvailable and Ok and not AddressFound then
    begin
      lpromptn($45C);
      if parseaddr(T, Zone, Net, Node, Point) then
        AddressFound := nodeexists(Zone, Net, Node);
      if AddressFound then
      begin
        lprintn($45D);
        PJamBuffer(msgptr)^.Header.Cost := NodelistRecord.Cost;
      end
      else
      begin
        lprintn($45E);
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

procedure doalias(Header: PJamBuffer; Action: Byte; Automatic: Boolean);
var
  Rename: Boolean;
  Choice: Char;
  Name: String[100];

  procedure SetName(NewName: String);
  begin
    addsubfield(2000, 'REALNAME: ' + getsubfield(2, Header), Header);
    setsubfield(2, NewName, Header);
  end;

begin
  case Action of
    1: if Automatic then lprintn($46B);
    2: begin
         if Automatic then
         begin
           lprintn($46C);
           Rename := True;
         end
         else Rename := pynq(LangStr($46D), False);
         if Rename then SetName(LangStr($473));
       end;
    3: begin
         SetName(LangStr($473));
         if Automatic then lprintn($46E);
       end;
    4: begin
         clearparams;
         setparam(1, msgfrom(Header, False));
         lprintn($46F);
         lpromptn($470);
         onek(Choice, #13'123');
         if Choice = '1' then SetName(LangStr($475))
         else if Choice = '2' then SetName(LangStr($474))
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
         lprintn($471);
         Name := '';
         input(LangStr($472), Name, 36, 0, 0);
         if Name <> '' then SetName(Name);
       end;
  end;
end;

procedure doanon;
var
  Anonymity: Integer;
  PrivatePost: Boolean;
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

procedure countlines(var Lines: Word);
var
  I: Word;
begin
  Lines := 1;
  for I := 1 to Word(msglen) do
    if (msgbuf^[I] = #13) or (msgbuf^[I] = #141) then Inc(Lines);
  if (msgbuf^[msglen] <> #13) and (msgbuf^[msglen] <> #141) then Inc(Lines);
end;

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

procedure findline(LineNumber: Integer; var StartAt, LineLength: LongInt);
var
  I, CurrentLine: Word;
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

function linetext(StartAt, LineLength: LongInt): String;
var
  Text: String;
begin
  Text := '';
  if StartAt > 0 then
  begin
    Move(msgbuf^[StartAt], Text[1], LineLength);
    Text[0] := Chr(LineLength);
  end;
  linetext := Text;
end;

procedure saveit(A, B: Boolean);
var
  BoxWidth, Indent, ReadAt, WriteAt, Last: Integer;
  Stamp: LongInt;
  Command: String[5];
  Line: String;
  Ch: Char;
  Footer: String[120];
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

procedure doquote;
var
  F: Text;
  UnusedCounter: LongInt; { original local slot }
  Position, Width: LongInt;
  UnusedFlag: Integer; { original local slot }
  Sender, Carry: String;
  Prefix: String[10];
  Done, ParagraphEnd: Boolean;

  procedure MakePrefix;
  var
    SpaceAt: Integer;
  begin
    Sender := trim(msgfrom(mheader, False));
    if Sender = LangStr($475) then Prefix := '"A"> '
    else if Sender = LangStr($474) then Prefix := '"PP"> '
    else if Sender = LangStr($473) then Prefix := '??> '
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

  procedure WriteQuote(Line: String);
  begin
    if iskludge(Line) then Exit;
    if istear(Line) or isorigin(Line) then Line[2] := '!';
    if (Line <> '') and not isquote(Line) then Line := Prefix + Line;
    WriteLn(F, Line);
  end;

  function ReadQuote(var Index: LongInt): String;
  var
    ScanAt, WrapAt: Integer;
    Ch: Char;
    Line: String;
    Complete: Boolean;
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

procedure writemsginf;
var
  F: Text;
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

procedure killmsgtmp;
begin
  kill(ConfigDir + '\MSGTMP');
  kill(ConfigDir + '\MSGINF');
end;

procedure editorheader(Width: Integer);
begin
  lprint(mln(LangStr($4C8), Width - 1 - lenn(LangStr($4C9))) +
                 LangStr($4C9));
end;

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

procedure stripkludges(KeepKludges: Boolean; ExtractSeenBy: Byte; Header: PJamBuffer);
var
  ReadAt, WriteAt, LineStart: LongInt;
  Ch: Char;
  Line: String;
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

procedure trimmsg;
var
  C: Char;
  OldLength: LongInt;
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

procedure readmsgfile(FileName: String; A, B: Boolean; var Ok: Boolean; var FirstLine: Integer);
var
  F: Text;
  Ch: Char;
  Line: String;
  SavedPauseMode: Byte;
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

procedure EditCopyRecipients;
var
  SavedName, SavedAddress: String;
  SavedField: Byte;
  Done, RecipientOK: Boolean;
  Index, ShiftIndex: Byte;
  Key: Char;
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
    lpromptn($4F6);
    onek(Key, LangStr($4F7) + #13);
    if LangChar($4F7, 1) = Key then
    begin
      if CopyRecipientCount = 20 then lprintn($4F9)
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
    else if LangChar($4F7, 2) = Key then
    begin
      if iniq(LangStr($4F8), Index, 1, CopyRecipientCount) then
      begin
        for ShiftIndex := Index to 19 do
          CopyRecipients[ShiftIndex] := CopyRecipients[Succ(Integer(ShiftIndex))];
        CopyRecipients[20].Name := '';
        Dec(CopyRecipientCount);
      end;
    end
    else if LangChar($4F7, 3) = Key then Done := True;
  end;
  tostat := SavedField;
  if SavedName <> '' then setsubfield(3, SavedName, msgptr);
  if SavedAddress <> '' then setsubfield(1, SavedAddress, msgptr);
end;

procedure EditCrossPostAreas;
var
  Input: String[5];
  Found, Done: Boolean;
  SavedArea, Area, Index, ShiftIndex: Integer;
begin
  SavedArea := board;
  Done := False;
  while not Done and not HangUp do
  begin
    if CrossPostCount > 0 then nl;
    for Area := 1 to CrossPostCount do
      sprint('`0E' + CrossPostAreas[Area].Name + ' #' + cstrl(CrossPostAreas[Area].DisplayNumber));
    Input := '';
    inputmain(LangStr($512), Input,
                   ['0'..'9', LangChar($513, 2), LangChar($513, 1)], 0, 5, 1, 0);
    if Input = LangChar($513, 2) then Done := True
    else if Input = LangChar($513, 1) then mbaselist(False, False)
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
        else if CrossPostCount = 10 then lprintn($51C)
        else
        begin
          loadboard(Area);
          if (CurrentMsgArea.Anonymous <> 1) or (CurrentMsgArea.mbtype = 2) or (CurrentMsgArea.MBPost = 2) then
            lprintn($51B)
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

procedure AttachMessageFile;
var
  LocalFile, Attached, NoSpace: Boolean;
  UploadPath: String[80];
  Reserved1: Byte;
  LogName: String[80];
  Reserved2: Byte;
  FileName: String[80];
  ProtocolKey: Char;
  Area: LongInt;
begin
  for Area := 1 to 10 do
    if CrossPostAreas[Area].AreaIndex <> -1 then
    begin
      lprintn($511);
      Exit;
    end;
  if (jfileattach in PJamBuffer(msgptr)^.Header.Attribute) and (CurrentMsgArea.MBFormat = 2) then
  begin
    lprintn($50F);
    Exit;
  end;
  if spd = 'KB' then LocalFile := True
  else if so then LocalFile := pynq(LangStr($2DC), True)
  else LocalFile := False;
  Attached := False;
  FileName := '';
  if LocalFile then
  begin
    NodelistInputHelp := LangStr($50D);
    inputset(LangStr($500), FileName, 40,
      ['!', '#'..'&', '(', ')', '-', '.', '0'..'9', ':', '@'..'Z', '\', '^', '_', '{', '}', '~']);
    if FileName <> '' then
    begin
      FileName := bslash(False, FileName);
      if not exist(FileName) then lprintn($504)
      else Attached := True;
    end;
    if (jfileattach in PJamBuffer(msgptr)^.Header.Attribute) or Attached then
      LocalFile := pynq(LangStr($501), False)
    else LocalFile := False;
    if LocalFile then Include(PJamBuffer(msgptr)^.Header.Attribute, jkillfiles)
    else Exclude(PJamBuffer(msgptr)^.Header.Attribute, jkillfiles);
  end
  else
  begin
    inputset(LangStr($500), FileName, 12,
      ['!', '#'..'&', '(', ')', '-', '.', '0'..'9', '@'..'Z', '^', '_', '{', '}', '~']);
    if FileName <> '' then
    begin
      if exist(Config.AttachPath + FileName) then lprintn($503)
      else
      begin
        LocalFile := True;
        if exist(ConfigDir + '\FILE\' + FileName) then
        begin
          if pynq(LangStr($502), True) then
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
            lprintn($4D9);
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
          lprintn($506);
          execbatch(LocalFile, UploadPath, ProtocolKey, Area, Area);
          if exist(ConfigDir + '\FILE\' + FileName) then
          begin
            if Protocol.Batch then checkdszlog(True, LogName, FileName, ProtocolKey, LocalFile);
            if LocalFile then
              CopyFile(Attached, NoSpace, True, ConfigDir + '\FILE\' + FileName, Config.AttachPath + FileName);
          end
          else lprintn($504);
        end;
      end;
      if Attached then Include(PJamBuffer(msgptr)^.Header.Attribute, jkillfiles);
    end;
  end;
  if Attached then
  begin
    lprintn($505);
    addsubfield(9, FileName, msgptr);
    Include(PJamBuffer(msgptr)^.Header.Attribute, jfileattach);
  end;
end;

procedure inmsg(Anon, B2, B3: Boolean; L: LongInt; var UserNum: LongInt; var Ok: Boolean); { $679D }
var
  SavedArea, I, J, LineCount, Column, ExitCode: Integer;
  PostedMessage: LongInt;
  Key: Char;
  SoftBreak: String[2];
  Line, OtherLine: String;
  LineStart, LineSize: LongInt;
  AllowCopies: Boolean;
  EditorDone, SaveRequested, LineEditor, QuoteHeaderWritten: Boolean;
  Reserved: array[1..5] of Byte; { original local slots }

  procedure ReadReplacementLine(var Line: String);
  var
    I, SpaceAt, Column: Integer;
    Key: Char;
    Done: Boolean;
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

  function ConfirmAbort: Boolean;
  var
    Accepted: Boolean;
  begin
    if Anon then
    begin
      lpromptn($47E);
      ConfirmAbort := False;
    end
    else
    begin
      Accepted := pynq(LangStr($47F), False);
      if Accepted then EditorDone := True;
      ConfirmAbort := Accepted;
    end;
  end;

  procedure DeleteLines;
  var
    Reserved: Word;
    FirstLine, LastLine: Integer;
    EndAt: LongInt;
  begin
    if LineCount = 1 then lprintn($480)
    else if inuq(LangStr($481), FirstLine, 1, LineCount - 1) then
      if inuq(LangStr($482), LastLine, FirstLine, LineCount - 1) then
        if (LastLine >= FirstLine) and (LastLine < LineCount) then
        begin
          findline(FirstLine, LineStart, LineSize);
          findline(LastLine, EndAt, LineSize);
          deletetext(LineStart, EndAt - LineStart + LineSize);
          countlines(Word(LineCount));
        end;
    nl;
  end;

  procedure ReplaceLineText;
  var
    Position, LineNumber: Integer;
    Reserved: Word;
    FindText, Replacement: String[61];
  begin
    FindText := '';
    Replacement := '';
    if LineCount = 1 then lprintn($480)
    else if inuq(LangStr($483), LineNumber, 1, LineCount - 1) then
    begin
      lprintn($484);
      findline(LineNumber, LineStart, LineSize);
      Line := linetext(LineStart, LineSize);
      sprint(rtrim(Copy(Line, 1, Length(Line) - 1)));
      input(LangStr($485), FindText, 60, 0, 0);
      if FindText <> '' then
      begin
        input(LangStr($486), Replacement, 60, 0, 0);
        findline(LineNumber, LineStart, LineSize);
        Line := linetext(LineStart, LineSize);
        Position := Pos(FindText, Line);
        if Position = 0 then lprintn($487)
        else
        begin
          deletetext(Position + LineStart - 1, Length(FindText));
          inserttext(Position + LineStart - 1, Replacement);
          getlinelen(LineStart, LineSize);
          lprintn($488);
          Line := linetext(LineStart, LineSize);
          sprint(rtrim(Copy(Line, 1, Length(Line) - 1)));
        end;
      end;
    end;
    nl;
  end;

  procedure InsertLine;
  var
    Reserved1: Word;
    LineNumber: Integer;
    Reserved2: Word;
  begin
    if LineCount = 1 then lprintn($480)
    else if msglen >= 65535 then lprintn($489)
    else if inuq(LangStr($48A), LineNumber, 1, LineCount - 1) then
    begin
      findline(LineNumber, LineStart, LineSize);
      Line := linetext(LineStart, LineSize);
      Key := Line[Length(Line)];
      lprintn($48B);
      ReadReplacementLine(Line);
      inserttext(LineStart, Line + Key);
      Inc(LineCount);
    end;
    nl;
  end;

  procedure ListLines(TailCount: Integer; TailOnly: Boolean);
  var
    LineNumber, StartAt, Count: LongInt;
    Numbered: Boolean;
    Color: Byte;
  begin
    LineNumber := 1;
    if TailOnly then
    begin
      Numbered := False;
      if LineCount - TailCount > 0 then LineNumber := LineCount - TailCount;
    end
    else
    begin
      Numbered := pynq(LangStr($48C), False);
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

  procedure InsertQuote;
  var
    QuoteFile: Text;
    ReservedLine: String[118]; { original local slot }
    Lines: array[1..9] of String[120];
    Header, Footer: String[120];
    I, First, Last, PageSize, LinesRead: Integer;
    Choice: Char;
    ReservedFlag: Boolean;
    Done, ReadPage, EndOfQuote: Boolean;

    procedure AppendQuoteLine(S: String);
    begin
      if msglen <= 65535 then
      begin
        addtext(S + #13);
        Inc(LineCount);
      end;
    end;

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

    procedure ReadQuoteLineNumber(Prompt: Word; var Answer: Integer; Default: Integer);
    begin
      lpromptn(Prompt);
      onek(Choice, #13'123456789');
      if Choice = #13 then Answer := Default
      else Answer := Ord(Choice) - Ord('0');
    end;

    function ExpandQuoteLine(S: String): String;
    var
      Expanded: String[120];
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
      if LangStr($445) <> '' then
      begin
        Header := ExpandQuoteLine(LangStr($445));
        Footer := ExpandQuoteLine(LangStr($446));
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
          lpromptn($4AE);
          onek(Choice, #13'123456789' + LangChar($4AF, 1));
          if LangChar($4AF, 1) = Choice then Done := True
          else if Choice = #13 then ReadPage := True
          else
          begin
            First := Ord(Choice) - Ord('0');
            if (First >= 1) and (First <= LinesRead) then
            begin
              setparam(4, cstrl(First));
              if First = LinesRead then Last := LinesRead
              else ReadQuoteLineNumber($493, Last, LinesRead);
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
          lpromptn($48E);
          onek(Choice, LangStr($48F) + #13);
          if LangChar($48F, 7) = Choice then Done := True
          else if (Choice = #13) or (LangChar($48F, 6) = Choice) then ReadPage := True
          else if LangChar($48F, 1) = Choice then
          begin
            AppendQuoteHeader;
            for I := 1 to LinesRead do AppendQuoteLine(Lines[I]);
            ReadPage := True;
          end
          else if LangChar($48F, 2) = Choice then
          begin
            ReadQuoteLineNumber($490, First, 1);
            if (First >= 1) and (First <= LinesRead) then
            begin
              AppendQuoteHeader;
              for I := First to LinesRead do AppendQuoteLine(Lines[I]);
              ReadPage := True;
            end
            else lprintn($47D);
          end
          else if LangChar($48F, 3) = Choice then
          begin
            ReadQuoteLineNumber($491, Last, LinesRead);
            if (Last >= 1) and (Last <= LinesRead) then
            begin
              AppendQuoteHeader;
              for I := 1 to Last do AppendQuoteLine(Lines[I]);
              ReadPage := True;
            end
            else lprintn($47D);
          end
          else if LangChar($48F, 4) = Choice then
          begin
            ReadQuoteLineNumber($492, First, 1);
            if (First >= 1) and (First <= LinesRead) then
            begin
              setparam(4, cstrl(First));
              ReadQuoteLineNumber($493, Last, LinesRead);
              if (Last >= First) and (Last <= LinesRead) then
              begin
                AppendQuoteHeader;
                for I := First to Last do AppendQuoteLine(Lines[I]);
                ReadPage := True;
              end;
            end;
            if not ReadPage then lprintn($47D);
          end
          else if LangChar($48F, 5) = Choice then
          begin
            ReadQuoteLineNumber($494, I, 0);
            if (I >= 1) and (I <= LinesRead) then
            begin
              AppendQuoteHeader;
              AppendQuoteLine(Lines[I]);
              ReadPage := True;
            end
            else lprintn($47D);
          end;
        end;
      end;
      Close(QuoteFile);
    end;
  end;

  procedure EditLine;
  var
    LineNumber: Integer;
    LineBreak: Char;
  begin
    if LineCount = 1 then lprintn($480)
    else if inuq(LangStr($495), LineNumber, 1, LineCount - 1) then
    begin
      findline(LineNumber, LineStart, LineSize);
      Line := linetext(LineStart, LineSize);
      LineBreak := Line[Length(Line)];
      lprintn($484);
      sprint(rtrim(Copy(Line, 1, Length(Line) - 1)));
      lprintn($48B);
      ReadReplacementLine(Line);
      deletetext(LineStart, LineSize);
      inserttext(LineStart, Line + LineBreak);
    end;
    nl;
  end;

  function ConfirmSave: Boolean;
  begin
    if msgempty then lprintn($496)
    else if pynq(LangStr($497), True) then
    begin
      EditorDone := True;
      SaveRequested := True;
    end;
    ConfirmSave := SaveRequested;
  end;

  procedure ChangeRecipient;
  var
    RecipientOK: Boolean;
  begin
    if Anon then lpromptn($47C)
    else
    begin
      RecipientOK := True;
      inputto(msgto(msgptr, False), toaddr(msgptr), RecipientOK);
      ptl(msgsubj(msgptr), False, RecipientOK);
      nl;
    end;
    lprintn($442);
  end;

  procedure ImportLocalFile;
  var
    Reserved: Word;
    Loaded: Boolean;
    ReservedText: String;
  begin
    Line := OtherLine;
    inputset(LangStr($498), Line, 40,
      ['!', '#'..'&', '(', ')', '-', '.', '0'..'9', ':', '@'..'Z', '\', '^', '_', '{', '}', '~']);
    if Line <> '' then Line := bslash(False, Line);
    if (Line = '') or not exist(Line) then lprintn($499)
    else
    begin
      OtherLine := Line;
      readmsgfile(OtherLine, False, True, Loaded, LineCount);
    end;
  end;

  procedure EditNetmailFlags;
  var
    Choice: Char;
    Reserved: Byte;
    Prompt: Word;
    Done: Boolean;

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
        lprintn($49A);
        lpromptn($49B);
        onek(Choice, LangStr($4A1) + #13);
        if Choice = #13 then Done := True
        else if LangChar($4A1, 1) = Choice then
          for Prompt := $49C to $4A0 do lprintn(Prompt)
        else if LangChar($4A1, 2) = Choice then Toggle(jcrash)
        else if LangChar($4A1, 3) = Choice then Toggle(jdirect)
        else if LangChar($4A1, 4) = Choice then
        begin
          Toggle(jkillfiles);
          if jkillfiles in Attribute then Exclude(Attribute, jtruncfiles);
        end
        else if LangChar($4A1, 5) = Choice then Toggle(jfilereq)
        else if LangChar($4A1, 6) = Choice then Toggle(jhold)
        else if LangChar($4A1, 7) = Choice then Toggle(jimmediate)
        else if LangChar($4A1, 8) = Choice then Toggle(jkillsent)
        else if LangChar($4A2, 9) = Choice then
        begin
          if CurrentMsgArea.MBPost <> 1 then Toggle(jprivate);
        end
        else if LangChar($4A2, 10) = Choice then
        begin
          Toggle(jtruncfiles);
          if jtruncfiles in Attribute then Exclude(Attribute, jkillfiles);
        end;
      end;
    end;
    nl;
  end;

  procedure EditMenu;
  var
    Reserved: Boolean;
    Done, ReturnedToEntry: Boolean;
    Choice: Char;
    Prompt: Word;
  begin
    Done := False;
    ReturnedToEntry := False;
    while not Done and not HangUp do
    begin
      lpromptn($4A2);
      onek(Choice, LangStr($4A9));
      if not HangUp then
        if LangChar($4A9, 1) = Choice then
          for Prompt := $4A3 to $4A8 do lprintn(Prompt)
        else if LangChar($4A9, 2) = Choice then
        begin
          if ConfirmAbort then Done := True
          else nl;
        end
        else if (Choice = #13) or (LangChar($4A9, 3) = Choice) then
        begin
          nl;
          lprintn($442);
          editorheader(ThisUser.LineLen);
          ListLines(5, True);
          Done := True;
          ReturnedToEntry := True;
        end
        else if LangChar($4A9, 4) = Choice then DeleteLines
        else if LangChar($4A9, 5) = Choice then ReplaceLineText
        else if LangChar($4A9, 6) = Choice then InsertLine
        else if LangChar($4A9, 7) = Choice then
        begin
          ListLines(0, False);
          nl;
        end
        else if LangChar($4A9, 8) = Choice then
        begin
          if CurrentMsgArea.mbtype <> 2 then lprintn($4AD)
          else if nlexists then
          begin
            nlsearch('');
            nl;
          end
          else lprintn($4AC);
        end
        else if LangChar($4A9, 9) = Choice then EditLine
        else if LangChar($4A9, 10) = Choice then
        begin
          if ConfirmSave then Done := True
          else nl;
        end
        else if LangChar($4A9, 11) = Choice then ChangeRecipient
        else if LangChar($4A9, 12) = Choice then
          if CurrentMsgArea.mbtype <> 2 then lprintn($4AD)
          else if not cso then
          begin
            nl;
            lprintn($4AA);
            nl;
          end
          else EditNetmailFlags;
    end;
  end;

  procedure SlashMenu;
  var
    Prompt: Integer;
    ProtocolKey, Choice: Char;
    Done, Uploaded: Boolean;
    Search: SearchRec;
    LogName, UploadName: String;
    TransferTime: LongInt;
  begin
    repeat
      Done := True;
      lpromptn($4B0);
      repeat
        getkey(Choice);
        Choice := UpCase(Choice);
      until (Pos(Choice, LangStr($4BD) + #13) <> 0) or HangUp;
      setc(CurrentMsgArea.Text_Color);
      for Prompt := 1 to lenn(LangStr($4B0)) do sprompt(#8' '#8);
      if not HangUp then
        if LangChar($4BD, 1) = Choice then
        begin
          for Prompt := $4B1 to $4BC do lprintn(Prompt);
          Done := False;
        end
        else if LangChar($4BD, 2) = Choice then
        begin
          if not ConfirmAbort then lprintn($442);
        end
        else if LangChar($4BD, 3) = Choice then
        begin
          if pynq(LangStr($4BF), False) then
          begin
            msglen := 0;
            LineCount := 1;
            QuoteHeaderWritten := False;
            lprintn($4C0);
            editorheader(ThisUser.LineLen);
          end
          else lprintn($442);
        end
        else if LangChar($4BD, 4) = Choice then EditMenu
        else if LangChar($4BD, 6) = Choice then
        begin
          if not cso then lprintn($4AA)
          else if msglen >= 65535 then lprintn($489)
          else ImportLocalFile;
        end
        else if LangChar($4BD, 7) = Choice then ListLines(0, False)
        else if LangChar($4BD, 8) = Choice then
        begin
          if CurrentMsgArea.mbtype <> 2 then lprintn($4AD)
          else if nlexists then
          begin
            nlsearch('');
            nl;
          end
          else lprintn($4AC);
        end
        else if LangChar($4BD, 9) = Choice then
        begin
          if not exist(ConfigDir + '\MSGTMP') then lprintn($4C1)
          else
          begin
            InsertQuote;
            nl;
            lprintn($442);
            editorheader(ThisUser.LineLen);
            ListLines(10, True);
          end;
        end
        else if LangChar($4BD, 10) = Choice then
        begin
          if not ConfirmSave then lprintn($442);
        end
        else if LangChar($4BD, 11) = Choice then ChangeRecipient
        else if LangChar($4BD, 12) = Choice then
        begin
          if not Config.MsgUploads then lprintn($4AB)
          else if msglen >= 65535 then lprintn($489)
          else if spd <> 'KB' then
          begin
            ProtocolKey := ThisUser.DefProtocol;
            selectprotocol(False, ProtocolKey);
            if ProtocolKey = '!' then
            begin
              lprintn($4D9);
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
            lprintn($4D8);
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
        else if LangChar($4BD, 13) = Choice then
          if CurrentMsgArea.mbtype <> 2 then lprintn($4AD)
          else if not cso then
          begin
            nl;
            lprintn($4AA);
            nl;
          end
          else
          begin
            EditNetmailFlags;
            nl;
            lprintn($442);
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
      lprintn($4C4);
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
        lprintn($4C3);
        LineEditor := True;
      end
      else if (ExitCode = 0) and exist(ConfigDir + '\MSGTMP') then
      begin
        readmsgfile(ConfigDir + '\MSGTMP', False, False, SaveRequested, LineCount);
        if SaveRequested then
        begin
          if Config.CheckFSESave then SaveRequested := pynq(LangStr($497), True)
          else SaveRequested := True;
        end
        else
        begin
          lprintn($4C6);
          SaveRequested := False;
        end;
      end
      else lprintn($4C7);
      if not SaveRequested then Ok := False;
    end;
    if LineEditor then
    begin
      lprintn($443);
      lprintn($444);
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
          lprintn($489);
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
                lprintn($4CE);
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
        if pynq(LangStr($4CF), False) then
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
          if AllowCopies then lprintn($4DB)
          else lprintn($4D0);
          for I := 1 to CopyRecipientCount do
          begin
            if CopyRecipients[I].Name = '' then Break;
            sprint('        ' + CopyRecipients[I].Name +
                           aonoff(CurrentMsgArea.mbtype = 2, ' (' + CopyRecipients[I].Address + ')', ''));
          end;
          if QuoteHeaderWritten then lprintn($4DC)
          else lprintn($4D1);
          showattach(msgptr, False, -8);
          if LineEditor then lprintn($4DD)
          else lprintn($4D2);
          for I := 1 to CrossPostCount do
          begin
            if CrossPostAreas[I].AreaIndex = -1 then Break;
            sprint('        ' + CrossPostAreas[I].Name + ' #' + cstrl(CrossPostAreas[I].DisplayNumber));
          end;
          lpromptn($4DE);
          onek(Key, LangStr($4DF) + #13);
          if LangChar($4DF, 1) = Key then
            if AllowCopies and (CrossPostCount = 0) then EditCopyRecipients
            else lprintn($4E0);
          if LangChar($4DF, 2) = Key then
            if QuoteHeaderWritten and (CrossPostCount = 0) then AttachMessageFile
            else lprintn($4E0);
          if LangChar($4DF, 3) = Key then
            if LineEditor and (CopyRecipientCount = 0) then EditCrossPostAreas
            else lprintn($4E0);
          if LangChar($4DF, 4) = Key then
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
      lpromptn($4D3);
      saveit(True, False);
      newmix(-1, PostedMessage);
      if B3 and (L <> 0) then linkreply(L, PostedMessage);
      MsgMaxMsgs(L, PostedMessage);
      for I := 1 to lenn(LangStr($4D3)) do
      begin
        sprompt('<');
        Delay(20);
        sprompt(#8' '#8#8);
      end;
      sprompt('*');
      Delay(20);
      sprompt(#8' '#8);
      setparam(1, cstrl(PostedMessage));
      lprintn($4D4);
      Ok := True;
      SavedArea := board;
      for I := 1 to CrossPostCount do
      begin
        initbrd(CrossPostAreas[I].AreaIndex);
        msglen := MessageTextLength;
        saveit(True, False);
        newmix(-1, LineSize);
        setparam(1, cstrl(LineSize));
        lprintn($4D5);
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
        lprintn($4FA);
      end;
      MsgMaxMsgs(UserNum, PostedMessage);
    end;
    killmsgtmp;
    fwdarea := -1;
    fwdnum := -1;
  end;
end;

end.
