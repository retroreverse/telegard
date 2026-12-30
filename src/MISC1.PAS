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

procedure newvotes;
var
  I, Pending: Integer;
  VoteR: VoteRec;
  Key: Char;
begin
  Pending := 0;
  OpenFile(VoteFile, $40, SizeOf(VoteRec));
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
    lprintn($171);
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

procedure ulist(S: astr);
var
  FileCount, I, Found: LongInt;
  InitialColor, SavedPauseMode, ProgressPercent: Byte;
  Prompt, RealNames, HeadingShown, ProgressShown: Boolean;
  Entry: UserRec;
  SearchText: String[67];
  DisplayLine: String;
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
  if S = '' then lprintn($646);
  Prompt := True;
  SavedPauseMode := pausemode;
  while Prompt and not HangUp do
  begin
    OpenFile(UserFile, $40, SizeOf(UserRec));
    FileCount := FileSize(UserFile);
    Close(UserFile);
    ProgressPercent := 0;
    ProgressShown := False;
    abort := False;
    if S = '' then
    begin
      S := '';
      NodelistInputHelp := LangStr($648);
      input(LangStr($647), S, 75, 1, 0);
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
      OpenFile(UserFile, $40, SizeOf(UserRec));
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
          lprompt(LangStr($649) + mln(cstrl(Round(I / FileCount * 100)) + '%', 4));
        end;

      if hiddenlist in Entry.Flags then DisplayLine := LangStr($64E)
      else DisplayLine := LangStr($64F);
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
            if S = '' then lprintn($64A)
            else lprintn($64B);
            lprintn($64C);
            lprintn($64D);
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
      for J := 1 to lennmci(LangStr($649)) + 4 do sprompt(#8' '#8);
    clearparams;
    setparam(1, cstrl(Found));
    if Found = 0 then lprint(aonoff(S = '', LangStr($650), LangStr($651)))
    else lprint(aonoff(S = '', LangStr($652), LangStr($653)));
    if Prompt then Prompt := pynq(LangStr($654), False);
    if Prompt then S := '';
  end;
  pausemode := SavedPauseMode;
end;

procedure todayscallers(S: astr);
var
  Caller: LCallers;
  Count: Word;
  Stamp: LongInt;
  RealNames, HeadingShown: Boolean;
  SavedPauseMode: Byte;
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
  OpenFile(LastOnFile, $40, SizeOf(LCallers));
  Caller.LogonTime := 0;
  while (Stamp + 86400 > Caller.LogonTime) and (not Eof(LastOnFile)) do
  begin
    Read(LastOnFile, Caller);
    if (Caller.LogonTime >= Stamp) and (Stamp + 86400 > Caller.LogonTime) then
      if (not Caller.Hidden) or cso then
      begin
        if not HeadingShown then
        begin
          lprintn($63F);
          lprintn($640);
          lprintn($641);
          HeadingShown := True;
        end;
        setparam(1, cstrl(Caller.Caller));
        setparam(2, aonoff(RealNames, Caller.RealName, Caller.Handle));
        setparam(3, Caller.Location);
        setparam(4, cstrl(Caller.Node));
        setparam(5, aonoff(Caller.LogonSpeed = 0, LangStr(8), cstrl(Caller.LogonSpeed)));
        setparam(6, ctime(Caller.LogonTime));
        setparam(7, ctime(Caller.LogoffTime));
        setparam(8, aonoff(Caller.NewUser, LangStr($63E), ''));
        if Caller.Hidden then lprintacr(LangStr($642))
        else lprintacr(LangStr($643));
        Inc(Count);
      end;
  end;
  if not abort then
  begin
    setparam(1, unix2ufmt(Stamp));
    setparam(2, cstrl(Count));
    if Count = 0 then lprintn($644)
    else lprintn($645);
  end;
  pausemode := SavedPauseMode;
  nl;
  Close(LastOnFile);
end;

procedure PageDelay(Duration: Word);
begin
  Delay(Duration);
end;

procedure reqchat(S: astr);
var
  ForcePage, Answered: Boolean;
  Target, Prompt, Reason: String;
  NoteCount: Word;
  Notes: array[1..500] of record
    Frequency, Duration: Word;
  end;

  procedure SendPageNotice(Recipient, Subject: String);
  var
    Sent: Boolean;
    UserNumber: Integer;
  begin
    if allcaps(Recipient) = 'SYSOP' then Recipient := Config.SysOpName;
    UserNumber := searchuser(Recipient, False);
    if UserNumber >= 0 then
    begin
      clearparams;
      setparam(1, Recipient);
      if pynq(LangStr($65D), False) then Sent := email1(0, Recipient, Subject, False);
    end;
  end;

  procedure ReadPageSound(FileName: String);
  var
    PageFile: Text;
    Line: String;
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

  procedure RingForChat;
  var
    Note: Word;
    Interval: Integer;
    Started, LastRing: LongInt;
    Key: Char;
  begin
    Started := ltime;
    Interval := Round(Config.ChatPageLen / 10);
    Note := 1;
    if NoteCount = 0 then Note := 0;
    repeat
      if outcom then sendcom1(#7);
      lpromptn($65A);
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
  if Prompt = '' then Prompt := LangStr($65B);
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
    else Reason := LangStr($65C);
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
        lprintn($659);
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

function MinutesText(Minutes: LongInt): String;
begin
  if Minutes = 0 then MinutesText := LangStr($671)
  else MinutesText := cstrl(Minutes) + LangStr($670);
end;

function LimitAmount(Amount, First, Second: LongInt; UseFirst, UseSecond: Boolean): LongInt;
var
  Limit: LongInt;
begin
  Limit := Amount;
  if UseFirst and (First < Limit) then Limit := First;
  if UseSecond and (Second < Limit) then Limit := Second;
  LimitAmount := Limit;
end;

procedure tbstatus;
var
  MaxBank, MaxDeposit, MaxWithdrawal: LongInt;
  Reserved: Byte;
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
    lprintn($667);
    lprintn($668);
    lprintn($669);
    if ThisUser.TBToday >= 0 then lprintn($66A)
    else lprintn($66B);
    if (ThisUser.TimeBank >= MaxBank) and (MaxBank > 0) then lprintn($663)
    else if (ThisUser.TBToday >= MaxDeposit) and (MaxDeposit > 0) then lprintn($674);
    if (MaxWithdrawal > 0) and (-1 * ThisUser.TBToday >= MaxWithdrawal) then lprintn($665);
    if choptime > 0 then lprintn($666);
  end;
end;

procedure tbdeposit;
var
  Maximum, Amount, MaxDeposit, MaxBank: LongInt;
  Selected: Word;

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
  if CannotDeposit then lprintn($66F)
  else
  begin
    Maximum := LimitAmount(nsl div 60, MaxDeposit - ThisUser.TBToday, MaxBank - ThisUser.TimeBank,
      MaxDeposit <> 0, MaxBank <> 0);
    setparam(3, cstrl(Maximum));
    NodelistInputHelp := cstrl(Maximum);
    Selected := Maximum;
    if inwq(LangStr($672), Selected, 0, $FFFF) then;
    Amount := Selected;
    nl;
    if Amount > Maximum then Amount := Maximum;
    if Amount > 0 then
    begin
      Inc(ThisUser.TBToday, Amount);
      Inc(ThisUser.TimeBank, Amount);
      Dec(ThisUser.TLToday, Amount);
      setparam(1, cstrl(Amount));
      lprintn($676);
      syslog('Time bank: Deposited ' + cstrl(Amount) + ' minutes.');
    end;
  end;
  nl;
end;

procedure tbwithdraw;
var
  Maximum, Amount, MaxWithdrawal: LongInt;
  Selected: Word;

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
    if inwq(LangStr($678), Selected, 0, $FFFF) then;
    Amount := Selected;
    if Amount > Maximum then Amount := Maximum;
    if Amount > 0 then
    begin
      Dec(ThisUser.TBToday, Amount);
      Dec(ThisUser.TimeBank, Amount);
      Inc(ThisUser.TLToday, Amount);
      setparam(1, cstrl(Amount));
      lprintn($67B);
      syslog('Time bank: Withdrew ' + cstrl(Amount) + ' minutes.');
    end;
  end;
end;

procedure tbtransfer;
var
  UserNumber, Amount: LongInt;
  Selected: Word;
  Recipient: String[45];
  Entry: UserRec;
begin
  tbstatus;
  if ThisUser.TimeBank = 0 then lprintn($6A1)
  else if inwq(LangStr($69F), Selected, 0, ThisUser.TimeBank) then
  begin
    Amount := Selected;
    if Amount > 0 then
    begin
      Recipient := '';
      input(LangStr($6A2), Recipient, 36, 3, 0);
      UserNumber := finduser(Recipient);
      if UserNumber >= 0 then
      begin
        OpenFile(UserFile, $40, SizeOf(UserRec));
        Seek(UserFile, UserNumber);
        Read(UserFile, Entry);
        Close(UserFile);
        Dec(ThisUser.TimeBank, Amount);
        setparam(1, cstrl(Amount));
        lprintn($6A3);
        syslog('Time bank: Transferred ' + cstrl(Amount) + ' minutes to ' + Entry.RealName + '.');
        AdjustUser(Entry.UserID, PackDelta(Amount, 0, 0, 0, 0, 0, 0));
        ssm(Entry.UserID, LangStr($6A0));
      end
      else lprintn($69E);
    end;
  end;
end;

procedure blackjack(S: astr);
type
  HandRec = record
    NextCard, Score: Byte;
    Cards: array[1..5] of String;
  end;
var
  Key: Char;
  Dealer, Player: HandRec;
  Winnings, MaxBet, BankLimit, Bet, Stake: Integer;
  ReservedIndex, NextInDeck: Integer;
  Deck: array[1..53] of String[3];
  Finished: Boolean;

  procedure BuildSuit(Suit: String; Number: Integer);
  var
    I: Integer;
    Rank: String;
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

  procedure ShuffleDeck;
  var
    I, J, Pick: Integer;
    Card: String;
  begin
    for I := 52 downto 1 do
    begin
      Pick := Random(I) + 1;
      Card := Deck[Pick];
      for J := Pick to I do Deck[J] := Deck[J + 1];
      Deck[I] := Card;
    end;
  end;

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
          else lpromptn($67F);
          sprompt(Hand.Cards[I] + '`07 ');
        end
        else sprompt('    ');
      if (Hand.Score = 21) and (Hand.NextCard = 3) then lprint(LangStr($683) + LangStr($684))
      else lprint(LangStr($683) + cstrl(Hand.Score));
    end
    else
    begin
      if (Hand.Cards[I][3] = 'H') or (Hand.Cards[I][3] = 'D') then setc($7C)
      else setc($70);
      sprint(Hand.Cards[1] + '`07 `7F ? `07');
    end;
  end;

  procedure Deal(var Hand: HandRec);
  begin
    Hand.Cards[Hand.NextCard] := Deck[NextInDeck];
    Inc(NextInDeck);
    Inc(Hand.NextCard);
  end;

  procedure PlayHand;
  var
    Reserved: Word;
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
      PrintHand(Dealer, False, $685);
      PrintHand(Player, True, $686);
      nl;
      if ((Player.Score = 21) and (Player.NextCard = 3)) or
        (Player.NextCard > 5) or (Player.Score > 21) then
      begin
        Finished := True;
        if Player.NextCard > 5 then lprintn($693);
      end
      else
      begin
        lpromptn($694);
        onek(Key, LangStr($695));
        if Key = LangChar($695, 2) then Finished := True
        else if Key = LangChar($695, 1) then
        begin
          if Player.NextCard < 6 then Deal(Player);
        end
        else if Key = LangChar($695, 3) then
        begin
          if ((Stake = Bet) and (Player.NextCard = 3)) and (Stake * 2 <= ThisUser.TimeBank) then
          begin
            if Stake * 2 <= ThisUser.TimeBank then
            begin
              if Stake > 0 then Stake := Stake * 2;
              setparam(1, cstrl(Stake));
              lprintn($697);
            end
            else lprintn($680);
          end
          else lprintn($696);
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
      PrintHand(Dealer, True, $685);
      PrintHand(Player, True, $686);
      nl;
      if ((Player.Score = 21) and (Player.NextCard = 3)) and
        not ((Dealer.Score = 21) and (Dealer.NextCard = 3)) then Finished := True
      else if Dealer.Score > 21 then
      begin
        lprintn($699);
        Dealer.Score := 0;
        Finished := True;
      end
      else if Dealer.Score >= Player.Score then Finished := True
      else if Dealer.NextCard = 6 then Finished := True
      else Deal(Dealer);
    end;
    if Dealer.Score = Player.Score then lprintn($69A)
    else if (Dealer.Score < Player.Score) and (Player.Score <= 21) then
    begin
      lprintn($69B);
      Inc(Winnings, Stake);
      Inc(ThisUser.TimeBank, Stake);
      if (BankLimit > 0) and (ThisUser.TimeBank > BankLimit) then
      begin
        ThisUser.TimeBank := BankLimit;
        lprintn($68F);
      end;
    end
    else
    begin
      if Player.Score > 21 then lprintn($69C);
      lprintn($69D);
      Dec(Winnings, Stake);
      Dec(ThisUser.TimeBank, Stake);
    end;
  end;

begin
  nl;
  MaxBet := value(S);
  Bet := 5;
  BankLimit := Config.TimeBankMax[ThisUser.SL];
  if MaxBet = 0 then lprintn($687)
  else
  begin
    Winnings := 0;
    lprintn($681);
    lprintn($682);
    repeat
      clearparams;
      setparam(1, MinutesText(ThisUser.TimeBank));
      setparam(2, MinutesText(Bet));
      setparam(3, MinutesText(Winnings));
      setparam(4, MinutesText(MaxBet));
      lprintn($688);
      lprintn($689);
      tleft;
      lpromptn($68C);
      onek(Key, LangStr($68D) + #13);
      if ((Key <> #13) and (Bet > ThisUser.TimeBank)) and (Key <> LangChar($68D, 3)) then
        Key := LangChar($68D, 1);
      if Key = LangChar($68D, 3) then
      begin
        if ThisUser.TimeBank >= BankLimit then
          if Winnings > 0 then lprintn($68E);
      end
      else if Key = LangChar($68D, 1) then
      begin
        if ThisUser.TimeBank > 0 then
        begin
          nl;
          if Bet > ThisUser.TimeBank then
          begin
            lprintn($691);
            Bet := ThisUser.TimeBank;
          end
          else Bet := MaxBet;
          if inuq(LangStr($692), Bet, 1, Bet) then;
          nl;
        end
        else
        begin
          lprintn($690);
          Bet := 0;
        end;
      end
      else if Key = LangChar($68D, 2) then PlayHand;
    until (Key = #13) or (Key = LangChar($68D, 3)) or HangUp;
  end;
end;

function percent(Part, Total: LongInt): String; { $2E19 }
var
  Text: String;
  Pct: Integer;
begin
  if (Part = 0) or (Total = 0) then percent := '  0' + LangChar($62, 1) + '0%'
  else
  begin
    Pct := (Part * 100) div Total;
    Text := mnr(Pct, 3);
    Pct := (Part * 100) mod Total;
    while Pct > 9 do Pct := Pct div 10;
    Text := Text + LangChar($62, 1) + cstrl(Pct) + '%';
    percent := Text;
  end;
end;

procedure ShowVote(AnsweringAll: Boolean; Question: Integer);
var
  Reply: String;
  Vote: VoteRec;
  Selected, Minimum, Answer: Integer;
  Reserved: Byte;

  procedure PrintQuestion(Results, AllowAbstain: Boolean);
  var
    LastAnswer: Integer;
  begin
    setparam(1, cstrl(Question));
    setparam(2, Vote.Question);
    setparam(3, cstrl(Vote.NumUsers));
    lprintn($6A4);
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
      if Answer = 0 then setparam(5, LangStr($6A5))
      else if Vote.NumAns + 1 = Answer then setparam(5, LangStr($6A6))
      else
      begin
        if Results then
        begin
          setparam(6, percent(Vote.Answer[Answer].NumRes, Vote.NumUsers));
          setparam(7, cstrl(Vote.Answer[Answer].NumRes));
        end;
        setparam(5, Vote.Answer[Answer].Desc);
      end;
      if ThisUser.Vote[Question] = Answer then lprintn($6A7)
      else lprintn($6A8);
      Inc(Answer);
    end;
  end;

begin
  OpenFile(VoteFile, $40, SizeOf(VoteRec));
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
      repeat until inuq(LangStr($6AA), Selected, Minimum, Answer - 1);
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
          input(LangStr($6AB), Reply, 60, 0, 2);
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
    OpenFile(VoteFile, $41, SizeOf(VoteRec));
    Seek(VoteFile, Question - 1);
    Write(VoteFile, Vote);
    Close(VoteFile);
  end;
end;

procedure vote;
var
  VoteR: VoteRec;
  Reply, Reserved, Options: astr;
  Done, ListQuestions: Boolean;
  Available, Question, Voted, Pending: Integer;
begin
  Reply := '';
  Done := False;
  ListQuestions := True;
  syslog('Entered voting booths');
  repeat
    Done := False;
    Options := 'Q?';
    abort := False;
    if ListQuestions then lprintacr(LangStr($6AC));
    Available := 0;
    for Question := 1 to NumVoteQs do
    begin
      OpenFile(VoteFile, $40, SizeOf(VoteRec));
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
          if ThisUser.Vote[Question] = 0 then lprintn($6AD)
          else lprintn($6AE);
        end;
        Options := Options + cstrl(Question);
      end;
    end;
    ListQuestions := False;
    if Available = 0 then
    begin
      lprintn($6AF);
      Done := True;
    end
    else
    begin
      Reply := '';
      inputmain(LangStr($6B1), Reply, ['0'..'9', '?', LangChar($6B2, 1), LangChar($6B2, 2),
        LangChar($6B2, 3)], 0, 2, 1, 0);
      if Reply = LangChar($6B2, 1) then
      begin
        Voted := 0;
        for Question := 1 to NumVoteQs do
          if not HangUp then
          begin
            OpenFile(VoteFile, $40, SizeOf(VoteRec));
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
        if Voted = 0 then lprintn($6B0);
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
        OpenFile(VoteFile, $40, SizeOf(VoteRec));
        Seek(VoteFile, Question - 1);
        Read(VoteFile, VoteR);
        Close(VoteFile);
        if (ThisUser.Vote[Question] = 0) and
          ((VoteR.NumAns <> 0) and VoteR.Active and aacs(VoteR.VoteACS)) then Inc(Pending);
      end;
      if Pending <> 0 then
      begin
        lprintn($6B3);
        Done := False;
      end;
    end;
  until Done or HangUp;
  if Available <> 0 then lprintn($6B4);
end;

procedure voteprint;
var
  Vote: VoteRec;
  User: UserRec;
  Report: Text;
  Question, Answer, UserNumber: Integer;
  Reserved: String[39];
begin
  Assign(Report, Config.DataPath + 'VOTES.TXT');
  Rewrite(Report);
  Writeln(Report);
  Writeln(Report, 'Votes as of ' + etime(ltime));
  lprintn($6B5);
  Answer := 1;
  for Question := 1 to NumVoteQs do
  begin
    OpenFile(VoteFile, $40, SizeOf(VoteRec));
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
        OpenFile(UserFile, $40, SizeOf(UserRec));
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
  lprintn($6B6);
end;

procedure lastcallers(S: astr);
var
  StartIndex, I, Count: Integer;
  RealNames: Boolean;
  Caller: LCallers;
  SavedPauseMode: Byte;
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
  lprintn($6B8);
  abort := False;
  clearparams;
  OpenFile(LastOnFile, $40, SizeOf(LCallers));
  if FileSize(LastOnFile) = 0 then lprintn($6B9)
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
        setparam(8, aonoff(Caller.NewUser, LangStr($63E), ''));
        if (not Caller.Hidden) or cso then
          if Caller.Hidden then lprintacr(LangStr($6BA))
          else lprintacr(LangStr($6BB));
      end;
      Inc(StartIndex);
    end;
  end;
  pausemode := SavedPauseMode;
  Close(LastOnFile);
  nl;
end;

end.
