unit SysOp3;

{ User Manager overlay, including validation levels and the record search engine. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

procedure uedit1;
procedure uedit(UserNum: Integer; Flag: Boolean);
procedure UpgradeUserLevel(var User: UserRec; UserNum: Integer);
procedure listlevels;
procedure autoval(var User: UserRec; UserNum: Integer; NewUser: Boolean; ValidationLevel: Char);

{ Public declarations expose the search state addresses in the linker map. }
var
  UserSearch: record
    SearchActive: Boolean;  { +0x00 Search active flag in SYSOP3 }
  SearchKeyword: String[36];  { Search keyword in SYSOP3 }
  SearchSkip: array[Char] of Byte;  { Search skip entries in SYSOP3 }
  SearchACS: String[40];  { Search access in SYSOP3 }
  LastOnLow: Word;  { Last on low in SYSOP3 }
  LastOnHigh: Word;  { Last on high in SYSOP3 }
  ExpiryLow: Integer;  { Expiry low in SYSOP3 }
  ExpiryHigh: Integer;  { Expiry high in SYSOP3 }
  SearchExpiryLevel: Char;  { Search expiry level in SYSOP3 }
  SearchLanguage: String[8];  { Search language in SYSOP3 }
  SearchFlags: UserFlags;  { Search flags in SYSOP3 }
  SearchStatus: UserStatus;  { Search status in SYSOP3 }
  SearchLevel: Char;  { Search level in SYSOP3 }
  PublicPostsLow: Word;  { Public posts low in SYSOP3 }
  PublicPostsHigh: Word;  { Public posts high in SYSOP3 }
  PrivatePostsLow: Word;  { Private posts low in SYSOP3 }
  PrivatePostsHigh: Word;  { Private posts high in SYSOP3 }
  NetPostsLow: Word;  { Net posts low in SYSOP3 }
  NetPostsHigh: Word;  { Net posts high in SYSOP3 }
  SearchProtocol: Char;  { Search protocol in SYSOP3 }
  UploadsLow: Word;  { Uploads low in SYSOP3 }
  UploadsHigh: Word;  { Uploads high in SYSOP3 }
  DownloadsLow: Word;  { Downloads low in SYSOP3 }
  DownloadsHigh: Word;  { Downloads high in SYSOP3 }
  UploadKBLow: LongInt;  { Upload KB low in SYSOP3 }
  UploadKBHigh: LongInt;  { Upload KB high in SYSOP3 }
  DownloadKBLow: LongInt;  { Download KB low in SYSOP3 }
  DownloadKBHigh: LongInt;  { Download KB high in SYSOP3 }
  FilePointsLow: LongInt;  { File points low in SYSOP3 }
  FilePointsHigh: LongInt;  { File points high in SYSOP3 }
  TotalTimeLow: LongInt;  { Total time low in SYSOP3 }
  TotalTimeHigh: LongInt;  { Total time high in SYSOP3 }
  CallsLow: Word;  { Calls low in SYSOP3 }
  CallsHigh: Word;  { Calls high in SYSOP3 }
  end;

implementation

uses
  MsgCtrl, QWK, Common3, Sysop21, Logon2, MsgBase, MsgKludg, CUser, ProtList;

const
  DosNameChars = ['!', '#'..'&', '('..')', '-', '0'..'9', '@'..'Z', '^'..'_', '{', '}'..'~'];

{ Call uedit from uedit1. }
procedure uedit1;
begin
  uedit(Integer(CurrentUserNum), True);
end;

{ List levels and update abort. }
procedure listlevels;
var
  Level: Char;
begin
  abort := False;
  sprint('`09Lev Description                              SL  +FP   +Cred +Bank ExpDay ToLev');
  sprint('--- ---------------------------------------- --- ----- ----- ----- ------ ---');
  for Level := 'A' to 'Z' do
  begin
    ReadValidationLevel(Level);
    if CurrentLevel.desc <> '' then
      print('`0B ' + Level + '  `0E' + mln(CurrentLevel.desc, 40) +
        ' `0A' + mln(cstrl(CurrentLevel.sl), 3) +
        ' ' + mln(cstrl(CurrentLevel.addfp), 5) +
        ' ' + mln(cstrl(CurrentLevel.addcredit), 5) +
        ' ' + mln(cstrl(CurrentLevel.addtb), 5) +
        ' `0B' + mln(aonoff(CurrentLevel.expireday = 0,
          'Never', cstrl(CurrentLevel.expireday)), 6) +
        ' ' + mln(aonoff(CurrentLevel.expireday = 0,
          'N/A', aonoff(CurrentLevel.tolevel = '!', 'Del', CurrentLevel.tolevel)), 3));
  end;
end;

{ Call lprompt and onek from UpgradeUserLevel. }
procedure UpgradeUserLevel(var User: UserRec; UserNum: Integer);
var
  Done: Boolean;  { Signals completion of the loop }
  Level: Char;  { Level for UpgradeUserLevel }
begin
  Done := False;
  repeat
    nl;
    lprompt('`09Upgrade to which level? (A-Z) ?=List <ENTER>=Quit : `0B');
    onek(Level, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ?'^M);
    if Level = '?' then
    begin
      nl;
      listlevels;
    end
    else if Level in ['A'..'Z'] then
    begin
      ReadValidationLevel(Level);
      if CurrentLevel.desc <> '' then
      begin
        nl;
        sprint('`07Selected level: `0E' + CurrentLevel.desc);
        if pynq('`0CUpgrade to this level? [~&Y]: `0B', False) then
        begin
          autoval(User, UserNum, True, Level);
          nl;
          sprint('User level upgraded to level ' + Level + ' ' + CurrentLevel.desc);
          Done := True;
        end;
      end
      else
        sprint('Validation level does not exist.');
    end
    else
    begin
      Done := True;
      sprint('User level not upgaded.');
    end;
  until Done;
end;

{ Update User.sl and User.ac during autoval. }
procedure autoval(var User: UserRec; UserNum: Integer; NewUser: Boolean; ValidationLevel: Char);
begin
  ReadValidationLevel(ValidationLevel);
  User.sl := CurrentLevel.sl;
  User.ac := CurrentLevel.ac;
  User.aflags1 := CurrentLevel.flags1;
  User.aflags2 := CurrentLevel.flags2;
  User.tltoday := Config.timeallow[CurrentLevel.sl];
  User.subdate := Common.date;
  if CurrentLevel.expireday > 0 then
    User.expiredate := FormatTimeStamp('%m/%d/%y', ltime + LongInt(CurrentLevel.expireday) * 86400)
  else
    User.expiredate := '';
  User.expireto := CurrentLevel.tolevel;
  User.level := ValidationLevel;
  if NewUser then
  begin
    Inc(User.credit, CurrentLevel.addcredit);
    Inc(User.timebank, CurrentLevel.addtb);
    Inc(User.filepoints, CurrentLevel.addfp);
  end;
  if UserNum = CurrentUserNum then newcomptables;
end;

{ Update User and UserCount during uedit. }
procedure uedit(UserNum: Integer; Flag: Boolean);
var
  User, SavedUser: UserRec;  { Working UserRec record }
  { Preserve the original editor stack offsets for the variables below. }
  Reserved: array[1..449] of Byte;  { Reserved storage }
  Text: astr;  { Text for uedit }
  UserCount, Matches, Reserved1, Reserved2, RecordNum: Integer;  { User count, matches, reserved1, reserved2 and record number for uedit }
  Changed: Boolean;  { Tracks pending edits }
  Reserved3, Reserved4: Byte;  { Reserved storage }
  SavedPause: Byte;  { Saved pause for uedit }
  Key, Choice: Char;  { Key and choice for uedit }

  { Edit user status and update Flags. }
  procedure EditUserStatus(var Flags: UserStatus);
  var
    Key: Char;  { Key for EditUserStatus }
  begin
    repeat
      nl;
      printopt2(25, '1. Locked out      ', syn(lockedout in Flags),
        '5. Chat activity   ', onoff(chatauto in Flags));
      printopt2(25, '2. Login alert     ', onoff(alert in Flags),
        '6. Chat separate   ', syn(chatseparate in Flags));
      printopt2(25, '3. Trap activity   ', onoff(trapactivity in Flags),
        '7. Slog separate   ', syn(slogseparate in Flags));
      printopt2(25, '4. Trap separate   ', syn(trapseparate in Flags),
        '', '');
      nl;
      lprompt('`09Toggle status or (Q)uit : `0B');
      onek(Key, '1234567Q');
      case Key of
        '1':
          if lockedout in Flags then Flags := Flags - [lockedout]
          else Flags := Flags + [lockedout];
        '2':
          if alert in Flags then Flags := Flags - [alert]
          else Flags := Flags + [alert];
        '3':
          if trapactivity in Flags then Flags := Flags - [trapactivity]
          else Flags := Flags + [trapactivity];
        '4':
          if trapseparate in Flags then Flags := Flags - [trapseparate]
          else Flags := Flags + [trapseparate];
        '5':
          if chatauto in Flags then Flags := Flags - [chatauto]
          else Flags := Flags + [chatauto];
        '6':
          if chatseparate in Flags then Flags := Flags - [chatseparate]
          else Flags := Flags + [chatseparate];
        '7':
          if slogseparate in Flags then Flags := Flags - [slogseparate]
          else Flags := Flags + [slogseparate];
      end;
    until (Key = 'Q') or HangUp;
  end;

  { Edit user flags using printopt2. }
  procedure EditUserFlags(var Flags: UserFlags);
  var
    Key: Char;  { Key for EditUserFlags }
  begin
    repeat
      nl;
      printopt2(31, '1. Sent newuser msg   ', syn(newusermsg in Flags),
        '5. Screen pausing   ', onoff(pause in Flags));
      printopt2(31, '2. Clear for msgs     ', onoff(clsmsg in Flags),
        '6. Menu Novice      ', onoff(novice in Flags));
      printopt2(31, '3. Full-line input    ', onoff(flinput in Flags),
        '7. Hidden caller    ', onoff(hiddenlog in Flags));
      printopt2(31, '4. Hotkeys            ', onoff(hotkey in Flags),
        '8. Hidden user      ', onoff(hiddenlist in Flags));
      nl;
      lprompt('`09Toggle flags or (Q)uit : `0B');
      onek(Key, '12345678Q');
      case Key of
        '1':
          if newusermsg in Flags then Flags := Flags - [newusermsg]
          else Flags := Flags + [newusermsg];
        '2':
          if clsmsg in Flags then Flags := Flags - [clsmsg]
          else Flags := Flags + [clsmsg];
        '3':
          if flinput in Flags then Flags := Flags - [flinput]
          else Flags := Flags + [flinput];
        '4':
          if hotkey in Flags then Flags := Flags - [hotkey]
          else Flags := Flags + [hotkey];
        '5':
          if pause in Flags then Flags := Flags - [pause]
          else Flags := Flags + [pause];
        '6':
          if novice in Flags then Flags := Flags - [novice]
          else Flags := Flags + [novice];
        '7':
          if hiddenlog in Flags then Flags := Flags - [hiddenlog]
          else Flags := Flags + [hiddenlog];
        '8':
          if hiddenlist in Flags then Flags := Flags - [hiddenlist]
          else Flags := Flags + [hiddenlist];
      end;
    until (Key = 'Q') or HangUp;
  end;

  { Evaluate RangeMatches using Value and High. }
  function RangeMatches(Low, High, Value: LongInt): Boolean;
  begin
    RangeMatches := (Low <= Value) and (High >= Value);
  end;

  { Update Start for uedit. }
  function MatchesCriterion(Criterion: Byte): Boolean;
  type
    UserBytes = array[1..SizeOf(UserRec)] of Char;
  var
    Start, Count, Index, Reserved: Word;  { Start, count, index and reserved for MatchesCriterion }
  begin
    case Criterion of
      1:
        if UserSearch.SearchKeyword <> '' then
        begin
          Count := Length(UserSearch.SearchKeyword);
          Index := 1;
          Start := 1;
          while (Index <= Count) and (Index + Start <= SizeOf(UserRec)) do
            if UpCase(UserBytes(User)[Index + Start]) = UserSearch.SearchKeyword[Index] then
              Inc(Index)
            else
            begin
              Inc(Start, UserSearch.SearchSkip[UpCase(UserBytes(User)[Start + Count + 1])]);
              Index := 1;
            end;
          MatchesCriterion := Index > Count;
        end
        else
          MatchesCriterion := True;
      2: MatchesCriterion := aacs1(User, UserSearch.SearchACS, 1);
      3: MatchesCriterion := RangeMatches(UserSearch.LastOnLow, UserSearch.LastOnHigh, (ltime - User.lastdate) div 86400);
      4: MatchesCriterion := RangeMatches(UserSearch.ExpiryLow, UserSearch.ExpiryHigh,
           (str2unix(User.expiredate) - ltime) div 86400);
      5: MatchesCriterion := (UserSearch.SearchExpiryLevel = #0) or (UserSearch.SearchExpiryLevel = User.expireto);
      6: MatchesCriterion := (User.language = UserSearch.SearchLanguage) or (UserSearch.SearchLanguage = '');
      7: MatchesCriterion := (UserSearch.SearchFlags * User.flags) = UserSearch.SearchFlags;
      8: MatchesCriterion := (UserSearch.SearchStatus * User.status) = UserSearch.SearchStatus;
      9: MatchesCriterion := (UserSearch.SearchLevel = #0) or (User.level = UserSearch.SearchLevel);
      10: MatchesCriterion := RangeMatches(UserSearch.PublicPostsLow, UserSearch.PublicPostsHigh, User.pubpost);
      11: MatchesCriterion := RangeMatches(UserSearch.PrivatePostsLow, UserSearch.PrivatePostsHigh, User.privpost);
      12: MatchesCriterion := RangeMatches(UserSearch.NetPostsLow, UserSearch.NetPostsHigh, User.netpost);
      13: MatchesCriterion := (UserSearch.SearchProtocol = #0) or (User.defprotocol = UserSearch.SearchProtocol);
      14: MatchesCriterion := RangeMatches(UserSearch.UploadsLow, UserSearch.UploadsHigh, User.uploads);
      15: MatchesCriterion := RangeMatches(UserSearch.DownloadsLow, UserSearch.DownloadsHigh, User.downloads);
      16: MatchesCriterion := RangeMatches(UserSearch.UploadKBLow, UserSearch.UploadKBHigh, User.uk);
      17: MatchesCriterion := RangeMatches(UserSearch.DownloadKBLow, UserSearch.DownloadKBHigh, User.dk);
      18: MatchesCriterion := RangeMatches(UserSearch.FilePointsLow, UserSearch.FilePointsHigh, User.filepoints);
      19: MatchesCriterion := RangeMatches(UserSearch.TotalTimeLow, UserSearch.TotalTimeHigh, User.totaltime);
      20: MatchesCriterion := RangeMatches(UserSearch.CallsLow, UserSearch.CallsHigh, User.totalcalls);
    end;
  end;

  { Clear criterion and update UserSearch.SearchActive. }
  procedure ClearCriterion(Criterion: Byte);
  begin
    case Criterion of
      0: UserSearch.SearchActive := False;
      1: UserSearch.SearchKeyword := '';
      2: UserSearch.SearchACS := '';
      3: begin UserSearch.LastOnLow := 0; UserSearch.LastOnHigh := High(Word); end;
      4: begin UserSearch.ExpiryLow := -32767; UserSearch.ExpiryHigh := MaxInt; end;
      5: UserSearch.SearchExpiryLevel := #0;
      6: UserSearch.SearchLanguage := '';
      7: UserSearch.SearchFlags := [newusermsg];
      8: UserSearch.SearchStatus := [];
      9: UserSearch.SearchLevel := #0;
      10: begin UserSearch.PublicPostsLow := 0; UserSearch.PublicPostsHigh := High(Word); end;
      11: begin UserSearch.PrivatePostsLow := 0; UserSearch.PrivatePostsHigh := High(Word); end;
      12: begin UserSearch.NetPostsLow := 0; UserSearch.NetPostsHigh := High(Word); end;
      13: UserSearch.SearchProtocol := #0;
      14: begin UserSearch.UploadsLow := 0; UserSearch.UploadsHigh := High(Word); end;
      15: begin UserSearch.DownloadsLow := 0; UserSearch.DownloadsHigh := High(Word); end;
      16: begin UserSearch.UploadKBLow := 0; UserSearch.UploadKBHigh := MaxLongInt; end;
      17: begin UserSearch.DownloadKBLow := 0; UserSearch.DownloadKBHigh := MaxLongInt; end;
      18: begin UserSearch.FilePointsLow := 0; UserSearch.FilePointsHigh := MaxLongInt; end;
      19: begin UserSearch.TotalTimeLow := 0; UserSearch.TotalTimeHigh := MaxLongInt; end;
      20: begin UserSearch.CallsLow := 0; UserSearch.CallsHigh := High(Word); end;
    end;
  end;

  { Clear search and update Criterion. }
  procedure ClearSearch;
  var
    Criterion: Byte;
  begin
    for Criterion := 0 to 20 do
      ClearCriterion(Criterion);
  end;

  { Return Match. }
  function MatchesSearch: Boolean;
  var
    Criterion: Byte;
    Match: Boolean;  { Match from MatchesCriterion }
  begin
    Match := False;
    if UserSearch.SearchActive then
      for Criterion := 1 to 20 do
      begin
        Match := MatchesCriterion(Criterion);
        if not Match then Break;
      end;
    MatchesSearch := Match;
  end;

  { Delete user mail and update SavedArea. }
  procedure DeleteUserMail;
  var
    MessageNo, I, SavedArea: Integer;  { Message no, i and saved area for DeleteUserMail }
    Sender, Recipient: String;  { Sender and recipient for DeleteUserMail }
    Name, RealName: String[36];  { Name and real name for DeleteUserMail }
    Counter: String[20];  { Counter from cstrl }
  begin
    SavedArea := Integer(board);
    board := -1;
    readboard := -1;
    initbrd(0);
    Counter := '';
    Name := allcaps(User.name);
    RealName := allcaps(User.realname);
    lprompt('`09Message #: `0B');
    for MessageNo := Integer(lomsg) to Integer(himsg) do
    begin
      for I := 1 to Length(Counter) do sprompt(#8);
      Counter := cstrl(MessageNo + 1) + ' of ' + cstrl(himsg + 1);
      sprompt(Counter);
      loadmhead(MessageNo);
      if curmsg <> -1 then
      begin
        Sender := allcaps(msgfrom(mheader, False));
        Recipient := allcaps(msgto(mheader, False));
        if not (31 in mheader^.attr) then
          if (RealName = Sender) or (RealName = Recipient) or (Name = Sender) or (Name = Recipient) then
          begin
            mheader^.attr := mheader^.attr + [31];
            savemhead1(MessageNo);
          end;
      end;
    end;
    for I := 1 to Length(Counter) do sprompt(#8' '#8);
    lprintn(16);
    loadboard(SavedArea);
  end;

  { Delete user votes using OpenFile. }
  procedure DeleteUserVotes;
  var
    Vote: VoteRec;  { Data read from VoteFile }
    I: Integer;
  begin
    OpenFile(VoteFile, 18, SizeOf(VoteRec));
    {$I+}
    for I := 1 to numvoteqs do
      if User.vote[I] > 0 then
      begin
        Seek(VoteFile, I - 1);
        Read(VoteFile, Vote);
        Dec(Vote.answer[User.vote[I]].numres);
        Dec(Vote.numusers);
        Seek(VoteFile, I - 1);
        Write(VoteFile, Vote);
        User.vote[I] := 0;
      end;
    Close(VoteFile);
    {$I-}
  end;

  { Toggle deleted and update User.status. }
  procedure ToggleDeleted;
  var
    Reserved: Word;  { Reserved storage }
    SavedUser: UserRec;  { Working UserRec record }
    SavedArea: LongInt;  { Saved area for ToggleDeleted }
    SavedFlags: MsgScanRec;  { Working MsgScanRec record }
  begin
    nl;
    if not (udeleted in User.status) then
    begin
      if fnodeletion in User.ac then
        pausemsg('User is protected from deletion.')
      else
      begin
        sprint('Deleting a user record will result');
        sprint('in the loss of all mail, voting');
        sprint('records, lastread pointers and qwk');
        sprint('pointers for that user.');
        nl;
        if pynq('`0CDelete this user? [~&Y]: `0B', False) then
        begin
          User.status := User.status + [udeleted];
          DeleteUserIdx(User.name);
          if allcaps(User.name) <> allcaps(User.realname) then
            DeleteUserIdx(User.realname);
          DeleteUserID(User.userID);
          DeleteUserVotes;
          SavedUser := ThisUser;
          SavedArea := mlastread;
          SavedFlags := MsgScanFlags;
          ThisUser := User;
          rsm(False);
          DeleteUserMail;
          nl;
          resetpointers;
          ThisUser := SavedUser;
          MsgScanFlags := SavedFlags;
          mlastread := SavedArea;
          User.userID := 0;
          syslog('* Deleted user: ' + caps(User.name));
        end;
      end;
    end
    else
    begin
      sprint('User is already toggled as deleted.');
      if pynq('`0CRestore this user? [~&Y]: `0B', False) then
      begin
        User.status := User.status - [udeleted];
        AddUserIdx(User.realname, UserNum);
        AddUserIdx(User.name, UserNum);
        NextUserID(User.userID);
        AddUserID(User.userID, UserNum);
      end;
    end;
  end;

  { Display options. }
  procedure DisplayOptions(Width, Color: Byte; Item1, Item2, Item3, Item4: astr);

    { Format option using mln. }
    function FormatOption(Item: String): String;
    begin
      if Item <> '' then
        FormatOption := '`07(' + colorcode(Color) + Item[1] + '`07)' +
          mln(Copy(Item, 2, 255), Width + 2)
      else
        FormatOption := '';
    end;

  begin
    sprompt(FormatOption(Item1));
    sprompt(FormatOption(Item2));
    sprompt(FormatOption(Item3));
    sprompt(rtrim(FormatOption(Item4)));
    nl;
  end;

  { Check CanEditSecurity for the caller using pausemsg. }
  function CanEditSecurity: Boolean;
  begin
    if (ThisUser.sl < User.sl) and (not inwfcmenu) then
    begin
      pausemsg('This option can not be changed by your security level.');
      CanEditSecurity := False;
    end
    else
      CanEditSecurity := True;
  end;


  { Edit user counters and update Changed. }
  procedure EditUserCounters;
  var
    Key: Char;  { Key for EditUserCounters }
    { Original counter editor stack slots. }
    ReservedText: String;  { Reserved storage }
    Reserved: Integer;  { Reserved storage }
  begin
    with User do
      repeat
        nl;
        printopt2(34, 'A. Current group   ', lastconf,
          'L. Uploads (k)     ', FormatNumber(uk, 0));
        printopt2(34, 'B. Message area    ', cstrl(lastmsg),
          'M. Downloads (k)   ', FormatNumber(dk, 0));
        printopt2(34, 'C. Public posts    ', FormatNumber(pubpost, 0),
          'N. Today dl (k)    ', FormatNumber(todaydk, 0));
        printopt2(34, 'D. Private posts   ', FormatNumber(privpost, 0),
          'O. File points     ', FormatNumber(filepoints, 0));
        printopt2(34, 'E. Netmail posts   ', FormatNumber(netpost, 0),
          'P. Total time      ', FormatNumber(totaltime, 0));
        printopt2(34, 'F. Net credits     ', FormatNumber(credit, 0),
          'R. Total calls     ', FormatNumber(totalcalls, 0));
        printopt2(34, 'G. Net debits      ', FormatNumber(debit, 0),
          'S. Today calls     ', cstrl(todaycalls));
        printopt2(34, 'H. File area       ', cstrl(lastfile),
          'T. Timebank        ', FormatNumber(timebank, 0));
        printopt2(34, 'I. Uploads         ', FormatNumber(uploads, 0),
          'U. Bank activity   ', FormatNumber(tbtoday, 0));
        printopt2(34, 'J. Downloads       ', FormatNumber(downloads, 0),
          'V. Time left       ', FormatNumber(tltoday, 0));
        printopt2(34, 'K. Today dl        ', FormatNumber(todaydl, 0),
          '', '');
        nl;
        if not Flag then sprint('`09(Local ONLY copy of user editor - SysOp editing user)');
        lprompt('`09Enter selection or (Q)uit : `0B');
        onek(Key, 'ABCDEFGHIJKLMNOPQRSTUV'^M);
        if (Key <> ^M) and (Key <> 'Q') then
          if CanEditSecurity then Changed := True
          else Key := ^M;
        case Key of
          'A':
            begin
              lprompt('`09Enter new group tag (A-Z,@): `0B');
              onek(lastconf, '@ABCDEFGHIJKLMNOPQRSTUVWXYZ');
            end;
          'B': inw('`09Enter last message area #: `1F', Integer(lastmsg), 0, 32000);
          'C': inw('`09Enter number of public posts: `1F', Integer(pubpost), 0, -1);
          'D': inw('`09Enter number of private posts: `1F', Integer(privpost), 0, -1);
          'E': inw('`09Enter number of netmail posts: `1F', Integer(netpost), 0, -1);
          'F': inl('`09Enter number of netmail credits: `1F', credit, 0, 999999);
          'G': inl('`09Enter numebr of netmail debits: `1F', debit, 0, 999999);
          'H': inw('`09Enter last file area #: `1F', Integer(lastfile), 0, 32000);
          'I': inw('`09Enter number of uploads: `1F', Integer(uploads), 0, -1);
          'J': inw('`09Enter number of downloads: `1F', Integer(downloads), 0, -1);
          'K': inw('`09Enter number of downloads today: `1F', Integer(todaydl), 0, -1);
          'L': inl('`09Enter number of kilobytes uploaded: `1F', uk, 0, 9999999);
          'M': inl('`09Enter number of kilobytes downloaded: `1F', dk, 0, 9999999);
          'N': inl('`09Enter number of kilobytes downloaded today: `1F', todaydk, 0, 9999999);
          'O': inl('`09Enter number of filepoints: `1F', filepoints, 0, 9999999);
          'P': inl('`09Enter total time spent on system: `1F', totaltime, 0, 9999999);
          'R': inw('`09Enter total number of calls: `1F', Integer(totalcalls), 0, -1);
          'S': ini('`09Enter number of calls today (~&1-~&2): `1F', todaycalls, 0, 255);
          'T': inw('`09Enter time stored in timebank: `1F', Integer(timebank), 0, -1);
          'U': inu('`09Enter timebank activity today (+dep,-with): `1F', tbtoday, -32000, 32000);
          'V': inu('`09Enter time left today: `1F', tltoday, -32000, 32000);
        end;
      until (Key = 'Q') or HangUp;
  end;

  { Format the status for display. }
  function StatusText(Flags: UserStatus): String;
  var
    Text: String;  { Text for StatusText }
  begin
    Text := '';
    if udeleted in Flags then Text := Text + 'Deleted ';
    if lockedout in Flags then Text := Text + 'Lockout ';
    if alert in Flags then Text := Text + 'Alert ';
    if trapseparate in Flags then Text := Text + 'Trap(s) '
    else if trapactivity in Flags then Text := Text + 'Trap ';
    if chatseparate in Flags then Text := Text + 'Chat(s) '
    else if chatauto in Flags then Text := Text + 'Chat ';
    if slogseparate in Flags then Text := Text + 'Slog(s) ';
    if Text = '' then Text := 'Normal';
    StatusText := Text;
  end;

  { Format the flags for display. }
  function FlagsText(Flags: UserFlags): String;
  var
    Text: String;  { Text for FlagsText }
  begin
    Text := '';
    if not (newusermsg in Flags) then Text := Text + 'NewUser ';
    if clsmsg in Flags then Text := Text + 'Clear ';
    if flinput in Flags then Text := Text + 'FlInp ';
    if hotkey in Flags then Text := Text + 'Hkeys ';
    if pause in Flags then Text := Text + 'Pause ';
    if novice in Flags then Text := Text + 'Novice ';
    if hiddenlog in Flags then Text := Text + 'hLog ';
    if hiddenlist in Flags then Text := Text + 'hList';
    if Text = '' then Text := 'None';
    FlagsText := Text;
  end;

  { Evaluate GraphicsText using Mode. }
  function GraphicsText(Mode: Byte): String;
  begin
    case Mode of
      0: GraphicsText := 'Text';
      1: GraphicsText := 'ANSI';
      2: GraphicsText := 'Avatar';
      3: GraphicsText := 'RIP';
    end;
  end;

  { Edit user settings and update Graphics. }
  procedure EditUserSettings;
  var
    Key: Char;  { Key for EditUserSettings }
    Graphics: String;  { Graphics from GraphicsText }
    Reserved: Integer;  { Reserved storage }
  begin
    with User do
      repeat
        nl;
        Graphics := GraphicsText(ugraphics);
        if ugraphics <> 0 then
          case fallback of
            1: Graphics := Graphics + ' -> ANSI, Text';
            2: Graphics := Graphics + ' -> Avatar, Text';
            3: Graphics := Graphics + ' -> RIP, Text';
          end;
        printopt2(53, 'A. Graphics   ', Graphics, 'H. QWK archive    ', qwkarc);
        printopt2(53, 'B. Screen     ', cstrl(linelen) + 'x' + cstrl(pagelen),
          'I. QWK fromuser   ', syn(qwkfromyou));
        printopt2(53, 'C. Status     ', StatusText(status), 'J. QWK BW-ctrl    ', syn(qwkbwctrl));
        printopt2(53, 'D. Flags      ', FlagsText(flags), 'K. Date format    ', ndatefmt(datefmt));
        printopt2(53, 'E. Mailbox    ', aonoff(mailbox = '', 'Open',
          aonoff(mailbox = 'CLOSED', 'Closed', 'Forwarded to -> ' + mailbox)), 'L. Language       ', language);
        if defprotocol <> '!' then LoadProtocol(defprotocol);
        printopt2(53, 'F. Protocol   ', aonoff(defprotocol = '!', 'Select at transfer', Protocol.Desc),
          'M. Lockfile       ', lockfile);
        printopt2(53, 'G. FSE type   ', aonoff(fsetype = 0, 'Never',
          aonoff(fsetype = 1, 'Always', 'Ask')), '', '');
        nl;
        if not Flag then sprint('`09(Local ONLY copy of user editor - SysOp editing user)');
        lprompt('`09Enter selection or (Q)uit : `0B');
        onek(Key, 'ABCDEFGHIJKLMQ'^M);
        if (Key <> ^M) and (Key <> 'Q') then
          if CanEditSecurity then Changed := True
          else Key := ^M;
        case Key of
          'A': cstuff(15, 3, False, User, UserNum);
          'B': cstuff(14, 3, False, User, UserNum);
          'C': EditUserStatus(User.status);
          'D': EditUserFlags(User.flags);
          'E': cstuff(17, 3, False, User, UserNum);
          'F': cstuff(25, 3, False, User, UserNum);
          'G': cstuff(16, 3, False, User, UserNum);
          'H': qwkconfig(User, '1');
          'I': qwkconfig(User, '2');
          'J': qwkconfig(User, '3');
          'K': cstuff(19, 3, False, User, UserNum);
          'L': cstuff(18, 3, False, User, UserNum);
          'M': inputset('`09Enter lockout filename: `1F', lockfile, 8, DosNameChars);
        end;
      until (Key = 'Q') or HangUp;
  end;

  { Check CanEditLocalOption for the caller using pausemsg. }
  function CanEditLocalOption: Boolean;
  begin
    if (spd <> 'KB') and (UserNum = 0) and Flag then
    begin
      pausemsg('This option can only be changed in a local login.');
      CanEditLocalOption := False;
    end
    else
      CanEditLocalOption := True;
  end;

  { Evaluate RangeText using DefaultLow and High. }
  function RangeText(Low, High, DefaultLow, DefaultHigh: LongInt): String;
  begin
    if (Low = DefaultLow) and (High = DefaultHigh) then
      RangeText := LangStr(7)
    else
      RangeText := cstrl(Low) + '..' + cstrl(High);
  end;

  { Read word range. }
  procedure ReadWordRange(var Low, High: Word; Min, Max: Word);
  begin
    if inwq('`09Enter lower matching bound (~&1-~&2): `0B', Low, Min, Max) then
      if inwq('`09Enter upper matching bound (~&1-~&2): `0B', High, Low, Max) then
      begin
      end;
  end;

  { Read integer range. }
  procedure ReadIntegerRange(var Low, High: Integer; Min, Max: Integer);
  begin
    if inuq('`09Enter lower matching bound (~&1-~&2): `0B', Low, Min, Max) then
      if inuq('`09Enter upper matching bound (~&1-~&2): `0B', High, Low, Max) then
      begin
      end;
  end;

  { Read long int range. }
  procedure ReadLongIntRange(var Low, High: LongInt; Min, Max: LongInt);
  begin
    if inlq('`09Enter lower matching bound (~&1-~&2): `0B', Low, Min, Max) then
      if inlq('`09Enter upper matching bound (~&1-~&2): `0B', High, Low, Max) then
      begin
      end;
  end;

  { Read search letter using lprompt. }
  procedure ReadSearchLetter(Prompt: astr; var Letter: Char);
  begin
    lprompt(Prompt);
    onek(Letter, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ');
  end;


  { Edit search and update UserSearch.SearchActive. }
  procedure EditSearch;
  var
    Key: Char;  { Key for EditSearch }
    Index, Count: Byte;  { Index and count for EditSearch }
  begin
    repeat
      nl;
      printopt('`0E!. Start engine   ', yesno(UserSearch.SearchActive));
      printopt('`0E*. Clear engine', '');
      nl;
      printopt('A. Text Keyword   ', qstr(UserSearch.SearchKeyword));
      printopt('B. ACS matching   ', qstr(UserSearch.SearchACS));
      printopt2(39, 'C. Laston days    ', RangeText(UserSearch.LastOnLow, UserSearch.LastOnHigh, 0, High(Word)),
        'L. Netmail posts  ', RangeText(UserSearch.NetPostsLow, UserSearch.NetPostsHigh, 0, High(Word)));
      printopt2(39, 'D. Expiry days    ', RangeText(UserSearch.ExpiryLow, UserSearch.ExpiryHigh, -32767, MaxInt),
        'M. Def protocol   ', aonoff(UserSearch.SearchProtocol <> #0, 'Protocol ' + UserSearch.SearchProtocol, LangStr(7)));
      printopt2(39, 'E. Expiry level   ',
        aonoff(UserSearch.SearchExpiryLevel <> #0, 'Level ' + UserSearch.SearchExpiryLevel, LangStr(7)),
        'N. Uploads (#)    ', RangeText(UserSearch.UploadsLow, UserSearch.UploadsHigh, 0, High(Word)));
      printopt2(39, 'F. Language       ', qstr(UserSearch.SearchLanguage),
        'O. Downloads (#)  ', RangeText(UserSearch.DownloadsLow, UserSearch.DownloadsHigh, 0, High(Word)));
      printopt2(39, 'G. User flags     ', FlagsText(UserSearch.SearchFlags),
        'P. Uploads (KB)   ', RangeText(UserSearch.UploadKBLow, UserSearch.UploadKBHigh, 0, MaxLongInt));
      printopt2(39, 'H. User status    ', StatusText(UserSearch.SearchStatus),
        'R. Downloads (KB) ', RangeText(UserSearch.DownloadKBLow, UserSearch.DownloadKBHigh, 0, MaxLongInt));
      printopt2(39, 'I. User level     ', aonoff(UserSearch.SearchLevel <> #0, 'Level ' + UserSearch.SearchLevel, LangStr(7)),
        'S. Filepoints     ', RangeText(UserSearch.FilePointsLow, UserSearch.FilePointsHigh, 0, MaxLongInt));
      printopt2(39, 'J. Public posts   ', RangeText(UserSearch.PublicPostsLow, UserSearch.PublicPostsHigh, 0, High(Word)),
        'T. Total time     ', RangeText(UserSearch.TotalTimeLow, UserSearch.TotalTimeHigh, 0, MaxLongInt));
      printopt2(39, 'K. Private posts  ', RangeText(UserSearch.PrivatePostsLow, UserSearch.PrivatePostsHigh, 0, High(Word)),
        'U. Total calls    ', RangeText(UserSearch.CallsLow, UserSearch.CallsHigh, 0, High(Word)));
      getselection(Key, 'ABCDEFGHIJKLMNOPQRSTU!*'^M);
      case Key of
        '!': UserSearch.SearchActive := True;
        '*':
          if pynq('`0CReally clear the engine (this will reset all values)? [~&Y]: `0B', False) then
            ClearSearch;
        'A':
          begin
            input('`09Enter search text keyword: `1F', UserSearch.SearchKeyword, 36, 1, 0);
            Count := Length(UserSearch.SearchKeyword);
            FillChar(UserSearch.SearchSkip, SizeOf(UserSearch.SearchSkip), Count + 1);
            for Index := 1 to Count do
              UserSearch.SearchSkip[UserSearch.SearchKeyword[Index]] := Count + 1 - Index;
          end;
        'B': inputdefault('`09Enter ACS to match: `1F', UserSearch.SearchACS);
        'C': ReadWordRange(UserSearch.LastOnLow, UserSearch.LastOnHigh, 0, High(Word));
        'D': ReadIntegerRange(UserSearch.ExpiryLow, UserSearch.ExpiryHigh, -32767, MaxInt);
        'E': ReadSearchLetter('`09Enter search expiry level: `0B', UserSearch.SearchExpiryLevel);
        'F': inputset('`09Enter language to match: `1F', UserSearch.SearchLanguage, 8, DosNameChars);
        'G': EditUserFlags(UserSearch.SearchFlags);
        'H': EditUserStatus(UserSearch.SearchStatus);
        'I': ReadSearchLetter('`09Enter search validation level: `0B', UserSearch.SearchLevel);
        'J': ReadWordRange(UserSearch.PublicPostsLow, UserSearch.PublicPostsHigh, 0, High(Word));
        'K': ReadWordRange(UserSearch.PrivatePostsLow, UserSearch.PrivatePostsHigh, 0, High(Word));
        'L': ReadWordRange(UserSearch.NetPostsLow, UserSearch.NetPostsHigh, 0, High(Word));
        'M': ReadSearchLetter('`09Enter search protocol: `0B', UserSearch.SearchProtocol);
        'N': ReadWordRange(UserSearch.UploadsLow, UserSearch.UploadsHigh, 0, High(Word));
        'O': ReadWordRange(UserSearch.DownloadsLow, UserSearch.DownloadsHigh, 0, High(Word));
        'P': ReadLongIntRange(UserSearch.UploadKBLow, UserSearch.UploadKBHigh, 0, MaxLongInt);
        'R': ReadLongIntRange(UserSearch.DownloadKBLow, UserSearch.DownloadKBHigh, 0, MaxLongInt);
        'S': ReadLongIntRange(UserSearch.FilePointsLow, UserSearch.FilePointsHigh, 0, MaxLongInt);
        'T': ReadLongIntRange(UserSearch.TotalTimeLow, UserSearch.TotalTimeHigh, 0, MaxLongInt);
        'U': ReadWordRange(UserSearch.CallsLow, UserSearch.CallsHigh, 0, High(Word));
      end;
    until (Key = 'Q') or HangUp;
  end;

begin
  OpenFile(UserFile, 66, SizeOf(UserRec));
  {$I+}
  if UserNum = CurrentUserNum then
  begin
    User := ThisUser;
    Seek(UserFile, UserNum);
    Write(UserFile, User);
  end;
  Seek(UserFile, UserNum);
  Read(UserFile, User);
  UserCount := FileSize(UserFile);
  Changed := False;
  Close(UserFile);
  {$I-}
  ClearSearch;
  Key := ' ';
  repeat
    abort := False;
    if Key <> '?' then
    begin
      cls;
      if SystemSettings.usereditlvl >= 0 then
      begin
        if not Flag then
        begin
          nl;
          sprint('`1F' + mln(
            centre('*** Editing online user - Local ONLY user editor ***', 80), 79) + '`07');
        end;
        nl;
        sprompt('`0EUser Editor - Editing ' + cstrl(UserNum + 1) +
          ' of ' + cstrl(UserCount) + '`07   Status: `0B');
        Text := '';
        if udeleted in User.status then Text := Text + '`0CDeleted'
        else if lockedout in User.status then Text := Text + '`0CLockedOut(' + User.lockfile + ')'
        else
        begin
          if trapseparate in User.status then Text := Text + 'Trap(sep) '
          else if trapactivity in User.status then Text := Text + 'Trap ';
          if chatseparate in User.status then Text := Text + 'ChatTrap(sep) '
          else if chatauto in User.status then Text := Text + 'ChatTrap ';
          if slogseparate in User.status then Text := Text + 'Log(sep) ';
          if alert in User.status then Text := Text + '*>Alert<* ';
        end;
        if Text = '' then Text := 'Normal';
        sprint(Text);
        nl;
        printopt2(44, 'Handle      : ', '`0E' + User.name, ' User-ID: ', '`0E' + cstr(User.userID));
        printopt2(44, 'Real name   : ', '`0E' + User.realname, ' Security: ', cstrl(User.sl));
        printopt2(44, 'Address     : ', User.street, ' Flag 1: ', arflags(User.aflags1));
        printopt2(44, 'Location    : ', User.location, ' Flag 2: ', arflags(User.aflags2));
        printopt2(44, 'Postal Code : ', User.postalcode, ' Restric: ', acflags(User.ac));
      end;
      if SystemSettings.usereditlvl >= 1 then
      begin
        printopt2(44, 'Data Phone  : ', User.dataph, ' Password : ', '<--hidden-->');
        case User.gender of
          'M': Text := 'Male ';
          'F': Text := 'Female ';
          '*': Text := 'N/A ';
        end;
        printopt2(44, 'Voice Phone : ', User.voiceph, ' Sex/Age : ',
          Text + User.birthdate + ' (' + cstrl(ageuser(User.birthdate)) + ')');
      end;
      if SystemSettings.usereditlvl >= 2 then
      begin
        ReadValidationLevel(User.level);
        nl;
        printopt2(44, 'User Comment: ', User.comment, ' Firston : ', User.firstdate);
        printopt2(44, 'Note 1 : ', User.notes[1], ' Laston  : ',
          unix2ufmt(User.lastdate) + FormatTimeStamp(' %h:%n', User.lastdate));
        printopt2(44, 'Note 2 : ', User.notes[2], ' PW Date : ', User.pwdate);
        printopt2(44, 'Note 3 : ', User.notes[3], ' Expire  : ', aonoff(User.expiredate = '', 'N/A',
          aonoff(User.expireto = '!', 'Delete', 'To level ' + User.expireto)));
        printopt2(40, 'Level  : ', User.level + ',' + CurrentLevel.desc, ' Subscription: ',
          aonoff(User.expiredate = '', 'No Expiry', User.subdate + ' -> ' + User.expiredate));
      end;
    end;
    nl;
    lprompt('`09Enter selection, (?)Help or (Q)uit : `0B');
    onek(Key, 'Q?[]{}*/;+NHALPDVC123EFR$GOT!#@SU^&%JI'^M);
    if Pos(Key, 'NHALPDVC123EFR$GOT!#@SU^') > 0 then Changed := True;
    if Pos(Key, 'Q?[]*/{};+J%&U'^M) = 0 then
      if not CanEditSecurity then Key := ^M;
    case Key of
      '?':
        begin
          nl;
          DisplayOptions(16, 11, 'Address', 'Handle', 'Security Level', '#Subscription');
          DisplayOptions(16, 11, 'CSysOp Comment', 'Location', 'TLaston Date', '%User Toggles');
          DisplayOptions(16, 11, 'Data Phone', 'Name', 'Voice Phone', '&Statistics');
          DisplayOptions(16, 11, 'EFlags 1', 'OFirston Date', '!PW Date', '1Note #1');
          DisplayOptions(16, 11, 'FFlags 2', 'Postal Code', '$Password', '2Note #2');
          DisplayOptions(16, 11, 'Gender/Age', 'Restrictions', '@Upgrade Level', '3Note #3');
          nl;
          DisplayOptions(16, 14, 'User change', ']Next record', '+List level', '^Delete user');
          DisplayOptions(16, 14, 'Jump record', '[Previous record', ';List type', 'Individual log');
          DisplayOptions(16, 14, '*Search engine', '}Next match', '{Prev match', '/List matches');
        end;
      '^': if CanEditLocalOption then ToggleDeleted;
      'A': cstuff(3, 3, False, User, UserNum);
      'N':
        begin
          cstuff(1, 3, False, User, UserNum);
          if (User.userID = 0) and (User.realname <> '') then
          begin
            sprompt('Creating User-ID . . . ');
            NextUserID(User.userID);
            AddUserID(User.userID, UserNum);
            sprint('Done.');
          end;
        end;
      'H':
        if Config.allowalias then cstuff(2, 3, False, User, UserNum)
        else pausemsg('System is toggled as REAL NAMES ONLY.');
      'I':
        if slogseparate in User.status then
        begin
          if exist(Config.logspath + cstr(User.userID) + '.LOG') then
          begin
            printf(Config.logspath + cstr(User.userID) + '.LOG');
            pausescr;
          end
          else pausemsg('There is currently no log for this user.');
        end
        else pausemsg('This user is not being logged separately.');
      'L': cstuff(4, 3, False, User, UserNum);
      'P': cstuff(5, 3, False, User, UserNum);
      'D': cstuff(6, 3, False, User, UserNum);
      'V': cstuff(7, 3, False, User, UserNum);
      'C': input('~SM`09Enter SysOp comment: `0B', User.comment, 40, 0, 0);
      '1': cstuff(11, 3, False, User, UserNum);
      '2': cstuff(12, 3, False, User, UserNum);
      '3': cstuff(13, 3, False, User, UserNum);
      'S':
        if CanEditLocalOption then
          ini('~SM`09Enter security level (~&1-~&2): `1F', User.sl, 0, 255);
      'E':
        begin
          nl;
          inputar(User.aflags1);
        end;
      'F':
        begin
          nl;
          inputar(User.aflags2);
        end;
      'R':
        begin
          nl;
          inputac(User.ac);
        end;
      '$': if CanEditLocalOption then cstuff(8, 3, False, User, UserNum);
      'G':
        begin
          cstuff(10, 3, False, User, UserNum);
          cstuff(9, 3, False, User, UserNum);
        end;
      'O':
        begin
          nl;
          inputdate('`09Enter firston date (~VD): `1F', User.firstdate);
        end;
      'T':
        if CanEditLocalOption then
        begin
          nl;
          inputdatetime('`09Enter laston date (~VD): `1F', User.lastdate, True, True);
        end;
      '*': EditSearch;
      '/':
        if UserSearch.SearchActive then
        begin
          SavedPause := pausemode;
          pausemode := 3;
          SavedUser := User;
          nl;
          sprint('`0EListing search engine matches:');
          Matches := 0;
          for RecordNum := 0 to UserCount - 1 do
          begin
            OpenFile(UserFile, 64, SizeOf(UserRec));
            {$I+}
            Seek(UserFile, RecordNum);
            Read(UserFile, User);
            Close(UserFile);
            {$I-}
            if MatchesSearch then
            begin
              if Matches = 0 then nl;
              lprintacr('`07' + mln(User.name, 30) + mln(User.realname, 30) +
                ' (Record #:' + cstrl(RecordNum + 1) + ')');
              Inc(Matches);
            end;
            if abort then Break;
          end;
          User := SavedUser;
          pausemode := SavedPause;
          pausemsg('`07Found `0C*`0E' + cstrl(Matches) + '`0C* `07matches.');
        end
        else pausemsg('No search engine criteria has been defined (Use * to define).');
      '!':
        if CanEditLocalOption then
        begin
          nl;
          inputdate('`09Enter last PW change date (~VD): `1F', User.pwdate);
        end;
      '@': if CanEditLocalOption then UpgradeUserLevel(User, UserNum);
      '#':
        if CanEditLocalOption then
        begin
          nl;
          lprompt('`09(E)nable or (D)isable subscription for this user? `0B');
          onek(Choice, 'ED'^M);
          if Choice = 'E' then
          begin
            lprompt('~SM`09Enter expiry level (A-Z,!=Delete): `0B');
            onek(User.expireto, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ!');
            nl;
            inputdate('`09Enter subscription starting date (~VD): `1F', User.subdate);
            inputdate('`09Enter subscription ending date (~VD): `1F', User.expiredate);
            nl;
          end;
          if Choice = 'D' then User.expiredate := '';
        end;
      ';':
        begin
          lprompt('`09Listing level (S)hort, (M)edium or (L)ong: `0B');
          onek(Choice, 'SML^M');
          if ReadSystemSettings then
          begin
            if Choice = 'S' then SystemSettings.usereditlvl := 0;
            if Choice = 'M' then SystemSettings.usereditlvl := 1;
            if Choice = 'L' then SystemSettings.usereditlvl := 2;
            WriteSystemSettings;
          end;
        end;
      '+':
        if ReadSystemSettings then
        begin
          SystemSettings.usereditlvl := (SystemSettings.usereditlvl + 1) mod 3;
          WriteSystemSettings;
        end;
      '&': EditUserCounters;
      '%': EditUserSettings;
      'U':
        if Flag then
        begin
          if Changed then
          begin
            OpenFile(UserFile, 65, SizeOf(UserRec));
            {$I+}
            Seek(UserFile, UserNum);
            Write(UserFile, User);
            Close(UserFile);
            {$I-}
          end;
          if UserNum = CurrentUserNum then ThisUser := User;
          Text := '';
          input('~SM`09Enter user name/search string: `1F', Text, 36, 1, 0);
          RecordNum := finduser(Text);
          if RecordNum > -1 then UserNum := RecordNum
          else pausemsg('User not found.');
          OpenFile(UserFile, 64, SizeOf(UserRec));
          {$I+}
          Seek(UserFile, UserNum);
          Read(UserFile, User);
          Close(UserFile);
          {$I-}
          if UserNum = CurrentUserNum then ThisUser := User;
          Changed := False;
        end;
      'J', ']', '[', '}', '{':
        if Flag then
        begin
          if Changed then
          begin
            OpenFile(UserFile, 65, SizeOf(UserRec));
            {$I+}
            Seek(UserFile, UserNum);
            Write(UserFile, User);
            Close(UserFile);
            {$I-}
          end;
          if UserNum = CurrentUserNum then ThisUser := User;
          if Key = 'J' then
            if inuq('`09Enter record # for jump (1-~&2): `0B', UserNum, 1, UserCount) then
              UserNum := UserNum - 1;
          Changed := False;
          RecordNum := UserNum;
          repeat
            if (Key = ']') or (Key = '}') then Inc(UserNum);
            if (Key = '[') or (Key = '{') then Dec(UserNum);
            OpenFile(UserFile, 64, SizeOf(UserRec));
            {$I+}
            if UserNum >= FileSize(UserFile) then UserNum := 0;
            if UserNum < 0 then UserNum := FileSize(UserFile) - 1;
            Seek(UserFile, UserNum);
            Read(UserFile, User);
            Close(UserFile);
            {$I-}
            if (UserNum = RecordNum) or (not UserSearch.SearchActive) then Changed := True
            else if (Key = '}') or (Key = '{') then Changed := MatchesSearch
            else Changed := True;
          until Changed;
          if UserNum = CurrentUserNum then ThisUser := User;
          Changed := False;
        end;
    end;
  until (Key = 'Q') or HangUp;
  if Changed then
  begin
    OpenFile(UserFile, 65, SizeOf(UserRec));
    {$I+}
    Seek(UserFile, UserNum);
    Write(UserFile, User);
    Close(UserFile);
    {$I-}
  end;
  if UserNum = CurrentUserNum then ThisUser := User;
  topscr;
end;

end.
