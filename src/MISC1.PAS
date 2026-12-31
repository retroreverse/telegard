unit MISC1;

{ User listings, paging, time bank, games, and voting. }

{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

uses Common;

function percent(Part, Total: LongInt): String; { $2E19 }

procedure voteprint;
procedure todayscallers(S: astr);

procedure lastcallers(S: astr);
procedure reqchat(S: astr);
procedure tbdeposit;
procedure blackjack(S: astr);
procedure tbstatus;
procedure tbtransfer;
procedure tbwithdraw;
procedure ulist(S: astr);
procedure vote;
procedure newvotes;

procedure PageDelay(Duration: Word);
procedure ShowVote(AnsweringAll: Boolean; Question: Integer);
function MinutesText(Minutes: LongInt): String;
function LimitAmount(Amount, First, Second: LongInt; UseFirst, UseSecond: Boolean): LongInt;

implementation

uses
  MSGKLUDG, BBSUtil, Common3, Crt, Dos, Email, Logon2, MiscX,
  WFCMenu;

{ Update Pending and abort during newvotes. }
procedure newvotes;
var
  I, Pending: Integer;  { I and pending for newvotes }
  VoteR: VoteRec;  { Data read from VoteFile }
  Key: Char;  { Key for newvotes }
begin
  Pending := 0;
  OpenFile(VoteFile, 64, SizeOf(VoteRec));
  for I := 1 to NumVoteQs do
  begin
    Seek(VoteFile, I - 1);
    Read(VoteFile, VoteR);
    if VoteR.Active then
    begin
      if VoteR.InitDate >= ThisUser.VoteDate then ThisUser.Vote[I] := 0;
      if VoteR.NumAns > 0 then
        if aacs(VoteR.VoteACS) then
          if ThisUser.Vote[I] = 0 then
            if not (rvoting in ThisUser.AC) then Inc(Pending);
    end;
  end;
  Close(VoteFile);
  clearparams;
  setparam(1, cstrl(Pending));
  if Pending > 0 then
  begin
    lprintn(369);
    if Config.ForceVoting then
    begin
      nl;
      while not ScriptInputIdle do getkey(Key);
      abort := False;
      pausescr;
      vote;
    end;
  end;
end;

{ Update RealNames and InitialColor during ulist. }
procedure ulist(S: astr);
var
  FileCount, I, Found: LongInt;  { File count, i and found for ulist }
  InitialColor, SavedPauseMode, ProgressPercent: Byte;  { Initial color, saved pause mode and progress percent for ulist }
  Prompt, RealNames, HeadingShown, ProgressShown: Boolean;  { Prompt, real names, heading shown and progress shown flag for ulist }
  Entry: UserRec;  { Data read from UserFile }
  SearchText: String[67];  { Search text from aonoff }
  DisplayLine: String;  { Display line from LangStr }
  J: Integer;
begin
  RealNames := False;
  if Pos(';', S) > 0 then
  begin
    RealNames := allcaps(Copy(S, 1, Pos(';', S) - 1)) = 'R';
    Delete(S, 1, Pos(';', S));
  end;
  InitialColor := 7;
  nl;
  if S = '' then lprintn(1606);
  Prompt := True;
  SavedPauseMode := pausemode;
  while Prompt and not HangUp do
  begin
    OpenFile(UserFile, 64, SizeOf(UserRec));
    FileCount := FileSize(UserFile);
    Close(UserFile);
    ProgressPercent := 0;
    ProgressShown := False;
    abort := False;
    if S = '' then
    begin
      S := '';
      NodelistInputHelp := LangStr(1608);
      input(LangStr(1607), S, 75, 1, 0);
      nl;
    end
    else Prompt := False;
    if S = '!' then S := '';
    S := allcaps(S);
    Found := 0;
    HeadingShown := False;
    pausemode := 3;
    clearparams;
    setparam(1, S);

    for I := 0 to FileCount - 1 do
    begin
      OpenFile(UserFile, 64, SizeOf(UserRec));
      Seek(UserFile, I);
      Read(UserFile, Entry);
      Close(UserFile);
      if S <> '' then
        if ProgressShown then
        begin
          if Round(I / FileCount * 100) mod 5 = 0 then
          begin
            ProgressPercent := Round(I / FileCount * 100);
            sprompt(#8#8#8#8 + mln(cstrl(ProgressPercent) + '%', 4));
          end;
        end
        else
        begin
          ProgressShown := True;
          lprompt(LangStr(1609) + mln(cstrl(Round(I / FileCount * 100)) + '%', 4));
        end;

      if hiddenlist in Entry.Flags then DisplayLine := LangStr($64E)
      else DisplayLine := LangStr(1615);
      SearchText := aonoff(RealNames, Entry.RealName, Entry.Name);
      setparam(2, highlight(SearchText, S));
      setparam(3, unix2ufmt(Entry.LastDate));
      setparam(4, ctime(Entry.LastDate));
      setparam(5, highlight(Entry.Location, S));
      SearchText := allcaps(SearchText + Entry.Location);
      setparam(6, cstrl(Entry.SL));
      if CurrentLevelCode <> Entry.Level then ReadValidationLevel(Entry.Level);
      setparam(7, CurrentLevel.Desc);

      if (S = '') or (Pos(S, SearchText) > 0) then
        if (not (lockedout in Entry.Status)) and ((not (udeleted in Entry.Status)) and
          ((not (hiddenlist in Entry.Flags)) or cso)) then
        begin
          if ProgressShown then sprompt(#13);
          if not HeadingShown then
          begin
            if S = '' then lprintn(1610)
            else lprintn(1611);
            lprintn(1612);
            lprintn(1613);
            HeadingShown := True;
          end;
          lprintacr(DisplayLine);
          ProgressShown := False;
          Inc(Found);
        end;
      if abort or HangUp then Break;
    end;
    pausemode := SavedPauseMode;
    if ProgressShown and not abort then
      for J := 1 to lennmci(LangStr(1609)) + 4 do sprompt(#8' '#8);
    clearparams;
    setparam(1, cstrl(Found));
    if Found = 0 then lprint(aonoff(S = '', LangStr(1616), LangStr(1617)))
    else lprint(aonoff(S = '', LangStr(1618), LangStr(1619)));
    if Prompt then Prompt := pynq(LangStr(1620), False);
    if Prompt then S := '';
  end;
  pausemode := SavedPauseMode;
end;

{ Update abort and RealNames during todayscallers. }
procedure todayscallers(S: astr);
var
  Caller: LCallers;  { Data read from LastOnFile }
  Count: Word;  { Count for todayscallers }
  Stamp: LongInt;  { Stamp for todayscallers }
  RealNames, HeadingShown: Boolean;  { Real names and heading shown flag for todayscallers }
  SavedPauseMode: Byte;  { Saved pause mode for todayscallers }
begin
  nl;
  abort := False;
  RealNames := False;
  HeadingShown := False;
  if Pos(';', S) > 0 then
  begin
    if allcaps(Copy(S, 1, Pos(';', S) - 1)) = 'R' then RealNames := True;
    Delete(S, 1, Pos(';', S));
  end;
  SavedPauseMode := pausemode;
  pausemode := 3;
  Stamp := rtime - value(S) * 24 * 60 * 60;
  Count := 0;
  clearparams;
  setparam(1, unix2ufmt(Stamp));
  setparam(2, '0');
  OpenFile(LastOnFile, 64, SizeOf(LCallers));
  Caller.LogonTime := 0;
  while (Stamp + 86400 > Caller.LogonTime) and (not Eof(LastOnFile)) do
  begin
    Read(LastOnFile, Caller);
    if (Caller.LogonTime >= Stamp) and (Stamp + 86400 > Caller.LogonTime) then
      if (not Caller.Hidden) or cso then
      begin
        if not HeadingShown then
        begin
          lprintn(1599);
          lprintn(1600);
          lprintn(1601);
          HeadingShown := True;
        end;
        setparam(1, cstrl(Caller.Caller));
        setparam(2, aonoff(RealNames, Caller.RealName, Caller.Handle));
        setparam(3, Caller.Location);
        setparam(4, cstrl(Caller.Node));
        setparam(5, aonoff(Caller.LogonSpeed = 0, LangStr(8), cstrl(Caller.LogonSpeed)));
        setparam(6, ctime(Caller.LogonTime));
        setparam(7, ctime(Caller.LogoffTime));
        setparam(8, aonoff(Caller.NewUser, LangStr(1598), ''));
        if Caller.Hidden then lprintacr(LangStr(1602))
        else lprintacr(LangStr(1603));
        Inc(Count);
      end;
  end;
  if not abort then
  begin
    setparam(1, unix2ufmt(Stamp));
    setparam(2, cstrl(Count));
    if Count = 0 then lprintn(1604)
    else lprintn(1605);
  end;
  pausemode := SavedPauseMode;
  nl;
  Close(LastOnFile);
end;

{ Handle PageDelay using Delay and Duration. }
procedure PageDelay(Duration: Word);
begin
  Delay(Duration);
end;

{ Update Prompt and Target during reqchat. }
procedure reqchat(S: astr);
var
  ForcePage, Answered: Boolean;  { Force page and answered flag for reqchat }
  Target, Prompt, Reason: String;  { Target, prompt and reason for reqchat }
  NoteCount: Word;  { Note count for reqchat }
  Notes: array[1..500] of record
    Frequency, Duration: Word;  { +0x00 Frequency and duration in MISC1 }
  end;

  { Send page notice and update Recipient. }
  procedure SendPageNotice(Recipient, Subject: String);
  var
    Sent: Boolean;  { Sent from email1 }
    UserNumber: Integer;  { User number from searchuser }
  begin
    if allcaps(Recipient) = 'SYSOP' then Recipient := Config.SysOpName;
    UserNumber := searchuser(Recipient, False);
    if UserNumber >= 0 then
    begin
      clearparams;
      setparam(1, Recipient);
      if pynq(LangStr(1629), False) then Sent := email1(0, Recipient, Subject, False);
    end;
  end;

  { Read page sound and update NoteCount. }
  procedure ReadPageSound(FileName: String);
  var
    PageFile: Text;  { File opened using FileName }
    Line: String;  { Line from ltrim }
  begin
    Assign(PageFile, FileName);
    OpenFile(PageFile, -1, 0);
    if IOResult = 0 then
    begin
      NoteCount := 0;
      while not Eof(PageFile) do
      begin
        ReadLn(PageFile, Line);
        if Pos(';', Line) <> 0 then Delete(Line, Pos(';', Line), Length(Line));
        Line := ltrim(Line);
        if Line <> '' then
        begin
          Inc(NoteCount);
          Notes[NoteCount].Frequency := value(Line);
          Notes[NoteCount].Duration := 0;
          if Pos(' ', Line) > 0 then
          begin
            Delete(Line, 1, Pos(' ', Line));
            Line := ltrim(Line);
            Notes[NoteCount].Duration := value(Line);
          end;
        end;
      end;
      Close(PageFile);
    end;
  end;

  { Update NoteCount for reqchat. }
  procedure DefaultPageSound;
  begin
    Notes[1].Frequency := 800;
    Notes[1].Duration := 33;
    Notes[2].Frequency := 1300;
    Notes[2].Duration := 35;
    Notes[3].Frequency := 1700;
    Notes[3].Duration := 37;
    Notes[4].Frequency := 2100;
    Notes[4].Duration := 39;
    Notes[5].Frequency := 3200;
    Notes[5].Duration := 45;
    Notes[6].Frequency := 2100;
    Notes[6].Duration := 39;
    Notes[7].Frequency := 1700;
    Notes[7].Duration := 37;
    Notes[8].Frequency := 1300;
    Notes[8].Duration := 35;
    Notes[9].Frequency := 800;
    Notes[9].Duration := 1;
    NoteCount := 9;
  end;

  { Update Started and Interval for reqchat. }
  procedure RingForChat;
  var
    Note: Word;  { Index into Notes }
    Interval: Integer;  { Interval for RingForChat }
    Started, LastRing: LongInt;  { Started and last ring for RingForChat }
    Key: Char;  { Key for RingForChat }
  begin
    Started := ltime;
    Interval := Round(Config.ChatPageLen / 10);
    Note := 1;
    if NoteCount = 0 then Note := 0;
    repeat
      if outcom then sendcom1(#7);
      lpromptn(1626);
      if outcom then sendcom1(#7);
      LastRing := ltime;
      repeat
        if (audiohours or ForcePage) and not shutupchatcall then
          if Note > 0 then
          begin
            Sound(Notes[Note].Frequency);
            PageDelay(Notes[Note].Duration);
            Inc(Note);
            if Note > NoteCount then Note := 1;
          end;
      until (ltime - LastRing >= Interval) or HangUp;
      if KeyPressed then
      begin
        Key := ReadKey;
        case Key of
          ' ':
            begin
              WriteConsoleText('');
              Answered := True;
              chatt := 0;
              pap := 0;
              chat;
            end;
          #13:
            begin
              NoSound;
              shutupchatcall := True;
            end;
          #0:
            if localkeys then
            begin
              Key := ReadKey;
              SysOpKeys(Key);
            end;
        end;
      end;
      wkey;
    until (abort or Answered) or (ltime - Started >= Config.ChatPageLen) or HangUp;
    NoSound;
    WriteConsoleText('');
  end;

begin
  Prompt := '';
  Target := S;
  abort := False;
  ForcePage := False;
  if Pos('F;', allcaps(Target)) = 1 then
  begin
    ForcePage := True;
    Delete(Target, 1, 2);
  end;
  if Pos(';', Target) > 0 then
  begin
    Prompt := Copy(Target, Pos(';', Target) + 1, Length(Target));
    Delete(Target, Pos(';', Target), Length(Target));
  end;
  if Prompt = '' then Prompt := LangStr(1627);
  Answered := False;
  nl;
  if (not ForcePage) and ((Config.ChatAttempts <= chatt) and not cso) then
  begin
    printf('goaway');
    syslog('Tried chatting more than ' + cstrl(Config.ChatAttempts) + ' times');
    SendPageNotice(Target, 'Maximum chat #' + cstrl(chatt) + ' - ' + ChatReasonText);
  end
  else
  begin
    if Config.ChatReason then
    begin
      Reason := '';
      input(Prompt, Reason, 70, 0, 0);
    end
    else Reason := LangStr(1628);
    if Reason <> '' then
    begin
      Inc(chatt);
      if (not ForcePage) and ((rchat in ThisUser.AC) or not sysop) then
      begin
        if Length(Reason) < 64 then syslog('`09Chat attempt: "' + Reason + '"`07')
        else
        begin
          syslog('`09Chat attempt:');
          sl1(' "' + Reason + '"`07');
        end;
      end
      else
      begin
        sl1('`09Chat: "' + Reason + '"`07');
        WriteConsoleText(' Press <SPACE> to chat or <ENTER> to SHUT UP for rest of call.');
        lprintn(1625);
        DefaultPageSound;
        ReadPageSound(Config.DataPath + 'PAGE.DAT');
        ReadPageSound(Config.DataPath + 'PAGE' + cstrl(ThisUser.SL) + '.DAT');
        RingForChat;
      end;
      if not Answered then
      begin
        ChatReasonText := Reason;
        printf('nosysop');
        SendPageNotice(Target, 'Chat #' + cstrl(chatt) + ' - ' + Reason);
      end
      else ChatReasonText := '';
      tleft;
    end;
  end;
end;

{ Evaluate MinutesText using Minutes and LangStr. }
function MinutesText(Minutes: LongInt): String;
begin
  if Minutes = 0 then MinutesText := LangStr(1649)
  else MinutesText := cstrl(Minutes) + LangStr(1648);
end;

{ Return Limit. }
function LimitAmount(Amount, First, Second: LongInt; UseFirst, UseSecond: Boolean): LongInt;
var
  Limit: LongInt;  { Limit for LimitAmount }
begin
  Limit := Amount;
  if UseFirst and (First < Limit) then Limit := First;
  if UseSecond and (Second < Limit) then Limit := Second;
  LimitAmount := Limit;
end;

{ Update MaxBank and MaxDeposit during tbstatus. }
procedure tbstatus;
var
  MaxBank, MaxDeposit, MaxWithdrawal: LongInt;  { Maximum bank, maximum deposit and maximum withdrawal for tbstatus }
  Reserved: Byte;  { Reserved storage }
begin
  MaxBank := Config.TimeBankMax[ThisUser.SL];
  MaxDeposit := Config.TimeDeposit[ThisUser.SL];
  MaxWithdrawal := Config.TimeWithdraw[ThisUser.SL];
  clearparams;
  setparam(1, MinutesText(ThisUser.TimeBank));
  setparam(2, MinutesText(MaxBank));
  setparam(3, MinutesText(nsl div 60));
  setparam(4, MinutesText(MaxDeposit));
  setparam(5, MinutesText(Abs(ThisUser.TBToday)));
  setparam(6, MinutesText(MaxWithdrawal));
  printf('BANKSTAT');
  if PrintfOk then
  begin
    lprintn(1639);
    lprintn(1640);
    lprintn(1641);
    if ThisUser.TBToday >= 0 then lprintn(1642)
    else lprintn(1643);
    if (ThisUser.TimeBank >= MaxBank) and (MaxBank > 0) then lprintn($663)
    else if (ThisUser.TBToday >= MaxDeposit) and (MaxDeposit > 0) then lprintn($674);
    if (MaxWithdrawal > 0) and (-1 * ThisUser.TBToday >= MaxWithdrawal) then lprintn($665);
    if choptime > 0 then lprintn(1638);
  end;
end;

{ Update MaxBank and MaxDeposit during tbdeposit. }
procedure tbdeposit;
var
  Maximum, Amount, MaxDeposit, MaxBank: LongInt;  { Maximum, amount, maximum deposit and maximum bank for tbdeposit }
  Selected: Word;  { Selected for tbdeposit }

  { Evaluate CannotDeposit using ThisUser and TBToday. }
  function CannotDeposit: Boolean;
  begin
    CannotDeposit := True;
    if (ThisUser.TBToday >= MaxDeposit) and (MaxDeposit <> 0) then Exit;
    if (ThisUser.TimeBank >= MaxBank) and (MaxBank <> 0) then Exit;
    CannotDeposit := False;
  end;

begin
  MaxBank := Config.TimeBankMax[ThisUser.SL];
  MaxDeposit := Config.TimeDeposit[ThisUser.SL];
  if (MaxBank <> 0) and (ThisUser.TimeBank > MaxBank) then ThisUser.TimeBank := MaxBank;
  tbstatus;
  if CannotDeposit then lprintn(1647)
  else
  begin
    Maximum := LimitAmount(nsl div 60, MaxDeposit - ThisUser.TBToday, MaxBank - ThisUser.TimeBank,
      MaxDeposit <> 0, MaxBank <> 0);
    setparam(3, cstrl(Maximum));
    NodelistInputHelp := cstrl(Maximum);
    Selected := Maximum;
    if inwq(LangStr(1650), Selected, 0, $FFFF) then;
    Amount := Selected;
    nl;
    if Amount > Maximum then Amount := Maximum;
    if Amount > 0 then
    begin
      Inc(ThisUser.TBToday, Amount);
      Inc(ThisUser.TimeBank, Amount);
      Dec(ThisUser.TLToday, Amount);
      setparam(1, cstrl(Amount));
      lprintn(1654);
      syslog('Time bank: Deposited ' + cstrl(Amount) + ' minutes.');
    end;
  end;
  nl;
end;

{ Update MaxWithdrawal and Maximum during tbwithdraw. }
procedure tbwithdraw;
var
  Maximum, Amount, MaxWithdrawal: LongInt;  { Maximum, amount and maximum withdrawal for tbwithdraw }
  Selected: Word;  { Selected for tbwithdraw }

  { Evaluate CannotWithdraw using ThisUser and TBToday. }
  function CannotWithdraw: Boolean;
  begin
    CannotWithdraw := True;
    if (ThisUser.TBToday + MaxWithdrawal <= 0) and (MaxWithdrawal > 0) then Exit;
    if choptime > 0 then Exit;
    CannotWithdraw := False;
  end;

begin
  MaxWithdrawal := Config.TimeWithdraw[ThisUser.SL];
  tbstatus;
  if (choptime > 0) or CannotWithdraw then lprintn($677)
  else
  begin
    Maximum := LimitAmount(ThisUser.TimeBank, ThisUser.TBToday + MaxWithdrawal, 0, MaxWithdrawal <> 0, False);
    setparam(3, cstrl(Maximum));
    Selected := Maximum;
    NodelistInputHelp := cstrl(Maximum);
    if inwq(LangStr(1656), Selected, 0, $FFFF) then;
    Amount := Selected;
    if Amount > Maximum then Amount := Maximum;
    if Amount > 0 then
    begin
      Dec(ThisUser.TBToday, Amount);
      Dec(ThisUser.TimeBank, Amount);
      Inc(ThisUser.TLToday, Amount);
      setparam(1, cstrl(Amount));
      lprintn(1659);
      syslog('Time bank: Withdrew ' + cstrl(Amount) + ' minutes.');
    end;
  end;
end;

{ Update Amount and Recipient during tbtransfer. }
procedure tbtransfer;
var
  UserNumber, Amount: LongInt;  { User number and amount for tbtransfer }
  Selected: Word;  { Selected for tbtransfer }
  Recipient: String[45];  { Recipient for tbtransfer }
  Entry: UserRec;  { Data read from UserFile }
begin
  tbstatus;
  if ThisUser.TimeBank = 0 then lprintn(1697)
  else if inwq(LangStr(1695), Selected, 0, ThisUser.TimeBank) then
  begin
    Amount := Selected;
    if Amount > 0 then
    begin
      Recipient := '';
      input(LangStr(1698), Recipient, 36, 3, 0);
      UserNumber := finduser(Recipient);
      if UserNumber >= 0 then
      begin
        OpenFile(UserFile, 64, SizeOf(UserRec));
        Seek(UserFile, UserNumber);
        Read(UserFile, Entry);
        Close(UserFile);
        Dec(ThisUser.TimeBank, Amount);
        setparam(1, cstrl(Amount));
        lprintn(1699);
        syslog('Time bank: Transferred ' + cstrl(Amount) + ' minutes to ' + Entry.RealName + '.');
        AdjustUser(Entry.UserID, PackDelta(Amount, 0, 0, 0, 0, 0, 0));
        ssm(Entry.UserID, LangStr(1696));
      end
      else lprintn(1694);
    end;
  end;
end;

{ Update MaxBet and Bet during blackjack. }
procedure blackjack(S: astr);
type
  HandRec = record
    NextCard, Score: Byte;  { +0x00 Next card and score in HandRec }
    Cards: array[1..5] of String;  { Cards entries in HandRec }
  end;
var
  Key: Char;  { Key from LangChar }
  Dealer, Player: HandRec;  { Working HandRec record }
  Winnings, MaxBet, BankLimit, Bet, Stake: Integer;  { Winnings, maximum bet, bank limit, bet and stake for blackjack }
  ReservedIndex, NextInDeck: Integer;  { Reserved storage }
  Deck: array[1..53] of String[3];  { Deck table for blackjack }
  Finished: Boolean;  { Finished flag for blackjack }

  { Build suit and update Rank. }
  procedure BuildSuit(Suit: String; Number: Integer);
  var
    I: Integer;
    Rank: String;  { Rank for BuildSuit }
  begin
    for I := Number * 13 - 12 to Number * 13 do
    begin
      Str(I - (Number - 1) * 13, Rank);
      case I - (Number - 1) * 13 of
        1: Rank := 'A';
        11: Rank := 'J';
        12: Rank := 'Q';
        13: Rank := 'K';
      end;
      Deck[I] := mrn(Rank, 2) + Suit;
    end;
  end;

  { Update Pick and Card for blackjack. }
  procedure ShuffleDeck;
  var
    I, J, Pick: Integer;  { I, j and pick for ShuffleDeck }
    Card: String;  { Card for ShuffleDeck }
  begin
    for I := 52 downto 1 do
    begin
      Pick := Random(I) + 1;
      Card := Deck[Pick];
      for J := Pick to I do Deck[J] := Deck[J + 1];
      Deck[I] := Card;
    end;
  end;

  { Prepare deck using Randomize. }
  procedure PrepareDeck;
  var
    I: Integer;
  begin
    for I := 1 to 4 do
      case I of
        1: BuildSuit('H', I);
        2: BuildSuit('D', I);
        3: BuildSuit('C', I);
        4: BuildSuit('S', I);
      end;
    Randomize;
    ShuffleDeck;
  end;

  { Print hand and update Hand.Score. }
  procedure PrintHand(var Hand: HandRec; Reveal: Boolean; Prompt: Word);
  var
    I: Integer;
  begin
    lpromptn(Prompt);
    Hand.Score := 0;
    for I := 1 to Hand.NextCard - 1 do
      case Hand.Cards[I][2] of
        '1'..'9': Inc(Hand.Score, value(Hand.Cards[I][2]));
        '0', 'J', 'Q', 'K': Inc(Hand.Score, 10);
      end;
    for I := 1 to Hand.NextCard - 1 do
      if Hand.Cards[I][2] = 'A' then
        if Hand.Score > 10 then Inc(Hand.Score)
        else Inc(Hand.Score, 11);
    if Reveal then
    begin
      for I := 1 to 5 do
        if Hand.Cards[I] <> '' then
        begin
          if (Hand.Cards[I][3] = 'H') or (Hand.Cards[I][3] = 'D') then lpromptn($67E)
          else lpromptn(1663);
          sprompt(Hand.Cards[I] + '`07 ');
        end
        else sprompt('    ');
      if (Hand.Score = 21) and (Hand.NextCard = 3) then lprint(LangStr($683) + LangStr($684))
      else lprint(LangStr(1667) + cstrl(Hand.Score));
    end
    else
    begin
      if (Hand.Cards[I][3] = 'H') or (Hand.Cards[I][3] = 'D') then setc($7C)
      else setc(112);
      sprint(Hand.Cards[1] + '`07 `7F ? `07');
    end;
  end;

  { Advance the counter for blackjack. }
  procedure Deal(var Hand: HandRec);
  begin
    Hand.Cards[Hand.NextCard] := Deck[NextInDeck];
    Inc(NextInDeck);
    Inc(Hand.NextCard);
  end;

  { Update Stake and Dealer.NextCard for blackjack. }
  procedure PlayHand;
  var
    Reserved: Word;  { Reserved storage }
  begin
    Stake := Bet;
    clearparams;
    setparam(1, cstrl(Stake));
    PrepareDeck;
    FillChar(Dealer, SizeOf(Dealer), 0);
    Dealer.Cards[1] := Deck[1];
    Dealer.Cards[2] := Deck[2];
    Dealer.NextCard := 3;
    FillChar(Player, SizeOf(Player), 0);
    Player.Cards[1] := Deck[3];
    Player.Cards[2] := Deck[4];
    Player.NextCard := 3;
    NextInDeck := 5;
    Finished := False;
    repeat
      nl;
      PrintHand(Dealer, False, 1669);
      PrintHand(Player, True, 1670);
      nl;
      if ((Player.Score = 21) and (Player.NextCard = 3)) or
        (Player.NextCard > 5) or (Player.Score > 21) then
      begin
        Finished := True;
        if Player.NextCard > 5 then lprintn(1683);
      end
      else
      begin
        lpromptn(1684);
        onek(Key, LangStr(1685));
        if Key = LangChar(1685, 2) then Finished := True
        else if Key = LangChar(1685, 1) then
        begin
          if Player.NextCard < 6 then Deal(Player);
        end
        else if Key = LangChar(1685, 3) then
        begin
          if ((Stake = Bet) and (Player.NextCard = 3)) and (Stake * 2 <= ThisUser.TimeBank) then
          begin
            if Stake * 2 <= ThisUser.TimeBank then
            begin
              if Stake > 0 then Stake := Stake * 2;
              setparam(1, cstrl(Stake));
              lprintn(1687);
            end
            else lprintn(1664);
          end
          else lprintn(1686);
        end;
      end;
    until Finished or HangUp;
    if Player.Score > 21 then Finished := True
    else
    begin
      if (Player.Score = 21) and (Player.NextCard = 3) then lprintn($698);
      nl;
      Finished := False;
    end;
    while (not Finished) and (not HangUp) do
    begin
      PrintHand(Dealer, True, 1669);
      PrintHand(Player, True, 1670);
      nl;
      if ((Player.Score = 21) and (Player.NextCard = 3)) and
        not ((Dealer.Score = 21) and (Dealer.NextCard = 3)) then Finished := True
      else if Dealer.Score > 21 then
      begin
        lprintn(1689);
        Dealer.Score := 0;
        Finished := True;
      end
      else if Dealer.Score >= Player.Score then Finished := True
      else if Dealer.NextCard = 6 then Finished := True
      else Deal(Dealer);
    end;
    if Dealer.Score = Player.Score then lprintn(1690)
    else if (Dealer.Score < Player.Score) and (Player.Score <= 21) then
    begin
      lprintn(1691);
      Inc(Winnings, Stake);
      Inc(ThisUser.TimeBank, Stake);
      if (BankLimit > 0) and (ThisUser.TimeBank > BankLimit) then
      begin
        ThisUser.TimeBank := BankLimit;
        lprintn(1679);
      end;
    end
    else
    begin
      if Player.Score > 21 then lprintn(1692);
      lprintn(1693);
      Dec(Winnings, Stake);
      Dec(ThisUser.TimeBank, Stake);
    end;
  end;

begin
  nl;
  MaxBet := value(S);
  Bet := 5;
  BankLimit := Config.TimeBankMax[ThisUser.SL];
  if MaxBet = 0 then lprintn(1671)
  else
  begin
    Winnings := 0;
    lprintn(1665);
    lprintn(1666);
    repeat
      clearparams;
      setparam(1, MinutesText(ThisUser.TimeBank));
      setparam(2, MinutesText(Bet));
      setparam(3, MinutesText(Winnings));
      setparam(4, MinutesText(MaxBet));
      lprintn(1672);
      lprintn(1673);
      tleft;
      lpromptn(1676);
      onek(Key, LangStr(1677) + #13);
      if ((Key <> #13) and (Bet > ThisUser.TimeBank)) and (Key <> LangChar($68D, 3)) then
        Key := LangChar(1677, 1);
      if Key = LangChar(1677, 3) then
      begin
        if ThisUser.TimeBank >= BankLimit then
          if Winnings > 0 then lprintn(1678);
      end
      else if Key = LangChar(1677, 1) then
      begin
        if ThisUser.TimeBank > 0 then
        begin
          nl;
          if Bet > ThisUser.TimeBank then
          begin
            lprintn(1681);
            Bet := ThisUser.TimeBank;
          end
          else Bet := MaxBet;
          if inuq(LangStr(1682), Bet, 1, Bet) then;
          nl;
        end
        else
        begin
          lprintn(1680);
          Bet := 0;
        end;
      end
      else if Key = LangChar(1677, 2) then PlayHand;
    until (Key = #13) or (Key = LangChar($68D, 3)) or HangUp;
  end;
end;

{ Compute the percentage for the display. }
function percent(Part, Total: LongInt): String; { $2E19 }
var
  Text: String;  { Text from mnr }
  Pct: Integer;  { Pct for percent }
begin
  if (Part = 0) or (Total = 0) then percent := '  0' + LangChar($62, 1) + '0%'
  else
  begin
    Pct := (Part * 100) div Total;
    Text := mnr(Pct, 3);
    Pct := (Part * 100) mod Total;
    while Pct > 9 do Pct := Pct div 10;
    Text := Text + LangChar(98, 1) + cstrl(Pct) + '%';
    percent := Text;
  end;
end;

{ Show vote and update Minimum. }
procedure ShowVote(AnsweringAll: Boolean; Question: Integer);
var
  Reply: String;  { Reply for ShowVote }
  Vote: VoteRec;  { Data read from VoteFile }
  Selected, Minimum, Answer: Integer;  { Selected, minimum and answer for ShowVote }
  Reserved: Byte;  { Reserved storage }

  { Print question and update abort. }
  procedure PrintQuestion(Results, AllowAbstain: Boolean);
  var
    LastAnswer: Integer;  { Last answer for PrintQuestion }
  begin
    setparam(1, cstrl(Question));
    setparam(2, Vote.Question);
    setparam(3, cstrl(Vote.NumUsers));
    lprintn(1700);
    abort := False;
    Answer := 1;
    LastAnswer := Vote.NumAns;
    if (not Results) and ((Vote.NumAns < NumVoteAs) and aacs(Vote.AddACS)) then
      LastAnswer := LastAnswer + 1;
    if AllowAbstain and not Results then Answer := 0;
    while Answer <= LastAnswer do
    begin
      setparam(4, cstrl(Answer));
      setparam(6, '');
      setparam(7, '');
      if Answer = 0 then setparam(5, LangStr(1701))
      else if Vote.NumAns + 1 = Answer then setparam(5, LangStr(1702))
      else
      begin
        if Results then
        begin
          setparam(6, percent(Vote.Answer[Answer].NumRes, Vote.NumUsers));
          setparam(7, cstrl(Vote.Answer[Answer].NumRes));
        end;
        setparam(5, Vote.Answer[Answer].Desc);
      end;
      if ThisUser.Vote[Question] = Answer then lprintn(1703)
      else lprintn(1704);
      Inc(Answer);
    end;
  end;

begin
  OpenFile(VoteFile, 64, SizeOf(VoteRec));
  Seek(VoteFile, Question - 1);
  Read(VoteFile, Vote);
  Close(VoteFile);
  clearparams;
  setparam(1, cstrl(Question));
  setparam(2, Vote.Question);
  setparam(3, cstrl(Vote.NumUsers));
  if ((Vote.NumAns = 0) or not Vote.Active) or not aacs(Vote.VoteACS) then
  begin
    if not AnsweringAll then lprintn($6A9);
  end
  else
  begin
    PrintQuestion(False, not Config.ForceVoting);
    if (not (rvoting in ThisUser.AC)) and not HangUp then
    begin
      nl;
      if Config.ForceVoting then Minimum := 1 else Minimum := 0;
      repeat until inuq(LangStr(1706), Selected, Minimum, Answer - 1);
      if (Selected >= Minimum) and (Selected < Answer) then
      begin
        if ThisUser.Vote[Question] <> 0 then
        begin
          Dec(Vote.Answer[ThisUser.Vote[Question]].NumRes);
          Dec(Vote.NumUsers);
        end;
        if Vote.NumAns < Selected then
        begin
          Reply := '';
          input(LangStr(1707), Reply, 60, 0, 2);
          if Reply <> '' then
          begin
            Inc(Vote.NumAns);
            Vote.Answer[Selected].Desc := Reply;
            Vote.Answer[Selected].NumRes := 0;
          end
          else Selected := 0;
        end;
        if Selected > 0 then
        begin
          Inc(Vote.Answer[Selected].NumRes);
          Inc(Vote.NumUsers);
        end;
        ThisUser.Vote[Question] := Selected;
        ThisUser.VoteDate := ltime;
        PrintQuestion(True, not Config.ForceVoting);
        if AnsweringAll then pausescr;
      end;
    end;
    OpenFile(VoteFile, 65, SizeOf(VoteRec));
    Seek(VoteFile, Question - 1);
    Write(VoteFile, Vote);
    Close(VoteFile);
  end;
end;

{ Update Reply and ListQuestions during vote. }
procedure vote;
var
  VoteR: VoteRec;  { Data read from VoteFile }
  Reply, Reserved, Options: astr;  { Reply, reserved and options for vote }
  Done, ListQuestions: Boolean;  { Done and list questions flag for vote }
  Available, Question, Voted, Pending: Integer;  { Available, question, voted and pending for vote }
begin
  Reply := '';
  Done := False;
  ListQuestions := True;
  syslog('Entered voting booths');
  repeat
    Done := False;
    Options := 'Q?';
    abort := False;
    if ListQuestions then lprintacr(LangStr(1708));
    Available := 0;
    for Question := 1 to NumVoteQs do
    begin
      OpenFile(VoteFile, 64, SizeOf(VoteRec));
      Seek(VoteFile, Question - 1);
      Read(VoteFile, VoteR);
      Close(VoteFile);
      if (VoteR.NumAns <> 0) and VoteR.Active and aacs(VoteR.VoteACS) then
      begin
        Inc(Available);
        if VoteR.InitDate >= ThisUser.VoteDate then ThisUser.Vote[Question] := 0;
        if ListQuestions and not abort then
        begin
          clearparams;
          setparam(1, cstrl(Question));
          setparam(2, VoteR.Question);
          setparam(3, cstrl(VoteR.NumUsers));
          if ThisUser.Vote[Question] = 0 then lprintn(1709)
          else lprintn(1710);
        end;
        Options := Options + cstrl(Question);
      end;
    end;
    ListQuestions := False;
    if Available = 0 then
    begin
      lprintn(1711);
      Done := True;
    end
    else
    begin
      Reply := '';
      inputmain(LangStr(1713), Reply, ['0'..'9', '?', LangChar(1714, 1), LangChar(1714, 2),
        LangChar(1714, 3)], 0, 2, 1, 0);
      if Reply = LangChar(1714, 1) then
      begin
        Voted := 0;
        for Question := 1 to NumVoteQs do
          if not HangUp then
          begin
            OpenFile(VoteFile, 64, SizeOf(VoteRec));
            Seek(VoteFile, Question - 1);
            Read(VoteFile, VoteR);
            Close(VoteFile);
            if (ThisUser.Vote[Question] = 0) and
              ((VoteR.NumAns <> 0) and VoteR.Active and aacs(VoteR.VoteACS)) then
            begin
              ShowVote(True, Question);
              Inc(Voted);
            end;
          end;
        if Voted = 0 then lprintn(1712);
      end;
      if (Reply = '') or (Reply = LangChar($6B2, 3)) then Done := True;
      if (Reply = LangChar($6B2, 2)) or (Reply = '?') then ListQuestions := True;
      if (value(Reply) >= 1) and (value(Reply) <= NumVoteQs) then
        ShowVote(False, value(Reply));
    end;
    if Config.ForceVoting and Done then
    begin
      Pending := 0;
      for Question := 1 to NumVoteQs do
      begin
        OpenFile(VoteFile, 64, SizeOf(VoteRec));
        Seek(VoteFile, Question - 1);
        Read(VoteFile, VoteR);
        Close(VoteFile);
        if (ThisUser.Vote[Question] = 0) and
          ((VoteR.NumAns <> 0) and VoteR.Active and aacs(VoteR.VoteACS)) then Inc(Pending);
      end;
      if Pending <> 0 then
      begin
        lprintn(1715);
        Done := False;
      end;
    end;
  until Done or HangUp;
  if Available <> 0 then lprintn(1716);
end;

{ Access VOTES.TXT. }
procedure voteprint;
var
  Vote: VoteRec;  { Data read from VoteFile }
  User: UserRec;  { Data read from UserFile }
  Report: Text;  { File opened using Config.DataPath }
  Question, Answer, UserNumber: Integer;  { Question, answer and user number for voteprint }
  Reserved: String[39];  { Reserved storage }
begin
  Assign(Report, Config.DataPath + 'VOTES.TXT');
  Rewrite(Report);
  Writeln(Report);
  Writeln(Report, 'Votes as of ' + etime(ltime));
  lprintn(1717);
  Answer := 1;
  for Question := 1 to NumVoteQs do
  begin
    OpenFile(VoteFile, 64, SizeOf(VoteRec));
    Seek(VoteFile, Question - 1);
    Read(VoteFile, Vote);
    Close(VoteFile);
    if Vote.NumAns <> 0 then
    begin
      Writeln(Report);
      Writeln(Report, Vote.Question);
      sprint(Vote.Question);
      for Answer := 1 to Vote.NumAns do
      begin
        Writeln(Report, '   ' + Vote.Answer[Answer].Desc);
        OpenFile(UserFile, 64, SizeOf(UserRec));
        UserNumber := 0;
        while not Eof(UserFile) do
        begin
          Seek(UserFile, UserNumber);
          Read(UserFile, User);
          if (User.Vote[Question] = Answer) and (User.VoteDate >= Vote.InitDate) then
            Writeln(Report, '      ' + User.Name);
          Inc(UserNumber);
        end;
        Close(UserFile);
      end;
    end;
  end;
  Close(Report);
  lprintn(1718);
end;

{ Update RealNames and SavedPauseMode during lastcallers. }
procedure lastcallers(S: astr);
var
  StartIndex, I, Count: Integer;  { Start index, i and count for lastcallers }
  RealNames: Boolean;  { Real names flag for lastcallers }
  Caller: LCallers;  { Data read from LastOnFile }
  SavedPauseMode: Byte;  { Saved pause mode for lastcallers }
begin
  S := allcaps(S);
  if Copy(S, 1, 2) = 'R;' then
  begin
    RealNames := True;
    Delete(S, 1, 2);
  end
  else RealNames := False;

  Count := 4;
  if cso then Count := 10;
  if S <> '' then
  begin
    Count := value(S);
    if Pos(';', S) > 0 then
      if cso then Count := value(Copy(S, Pos(';', S) + 1, Length(S)));
  end;
  SavedPauseMode := pausemode;
  pausemode := 3;
  lprintn(1720);
  abort := False;
  clearparams;
  OpenFile(LastOnFile, 64, SizeOf(LCallers));
  if FileSize(LastOnFile) = 0 then lprintn(1721)
  else
  begin
    for I := FileSize(LastOnFile) - 1 downto 0 do
    begin
      if Count = 0 then Break;
      StartIndex := I;
      Seek(LastOnFile, I);
      Read(LastOnFile, Caller);
      if (Caller.Caller <> SessionCallerNumber) and ((not Caller.Hidden) or cso) then Dec(Count);
    end;
    while not Eof(LastOnFile) do
    begin
      Seek(LastOnFile, StartIndex);
      Read(LastOnFile, Caller);
      if (Caller.Caller <> SessionCallerNumber) and ((not Caller.Hidden) or cso) then
      begin
        setparam(1, cstrl(Caller.Caller));
        setparam(2, aonoff(RealNames, Caller.RealName, Caller.Handle));
        setparam(3, Caller.Location);
        setparam(4, cstrl(Caller.Node));
        setparam(5, aonoff(Caller.LogonSpeed = 0, LangStr(8), cstrl(Caller.LogonSpeed)));
        setparam(6, ctime(Caller.LogonTime));
        setparam(7, ctime(Caller.LogoffTime));
        setparam(8, aonoff(Caller.NewUser, LangStr(1598), ''));
        if (not Caller.Hidden) or cso then
          if Caller.Hidden then lprintacr(LangStr(1722))
          else lprintacr(LangStr(1723));
      end;
      Inc(StartIndex);
    end;
  end;
  pausemode := SavedPauseMode;
  Close(LastOnFile);
  nl;
end;

end.
