{ Voting topic administration. }
unit SYSOP10;

{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

procedure editvote(Index: Byte);
procedure initvotes;
procedure addvote;

implementation

uses
  SYSOP1, Common, Common3, Sysop21;

{ Edit vote and update Reinitialize. }
procedure editvote(Index: Byte);
var
  Key: Char;  { Key for editvote }
  I, AnswerNo: Byte;  { I and answer no for editvote }
  AnswerText: String;  { Answer text for editvote }
  Vote: VoteRec;  { Data read from VoteFile }
  Reinitialize: Boolean;  { Reinitialize from pynq }
begin
  OpenFile(VoteFile, 64, SizeOf(VoteRec));
  Seek(VoteFile, Index - 1);
  Read(VoteFile, Vote);
  Close(VoteFile);
  Reinitialize := False;
  Key := '!';
  repeat
    if Key <> '?' then
    begin
      sysophead('Voting Question Manager - Editing #' + cstrl(Index));
      printopt('!. Active     ', syn(Vote.Active));
      printopt('1. Question   ', Vote.Question);
      printopt('   Answers    ', '   #0 - No Comment');
      for AnswerNo := 1 to Vote.NumAns do
        printopt('              ', '   #' + mn(AnswerNo, 2) +
                       '- ' + Vote.Answer[AnswerNo].Desc);
      printopt('2. Vote ACS   ', qstr(Vote.VoteACS));
      printopt('3. AddA ACS   ', qstr(Vote.AddACS));
      if Reinitialize or (Vote.NumAns = 0) then
        nl;
      if Reinitialize then
        sprint('`0CQuestion will be re-initialized after editing.');
      if Vote.NumAns = 0 then
        sprint('`0CQuestion has no answers defined.');
    end;
    nl;
    lprompt('`09Edit menu (?=Help) : `0B');
    onek(Key, 'Q!1234ADIM?R'#13);
    case Key of
      '?':
        begin
          nl;
          keyprompt(18, 11, #13'Redisplay', '#Modify Item');
          keyprompt(18, 11, 'Add answer', 'Modify answer');
          keyprompt(18, 11, 'Delete answer', 'Reset question');
          keyprompt(18, 11, 'Insert answer', 'Quit');
        end;
      'R':
        begin
          for AnswerNo := 1 to numvoteas do
            Vote.Answer[AnswerNo].NumRes := 0;
          Vote.NumUsers := 0;
          Vote.InitDate := ltime;
          Reinitialize := True;
        end;
      '1':
        begin
          input('~SM`07Enter voting question (75 chars max):~SM`09:`1F', Vote.Question, 75, 0, 2);
          Reinitialize := True;
        end;
      '!':
        begin
          Vote.Active := not Vote.Active;
          Reinitialize := True;
        end;
      '2': inputdefault('~SM`07Enter voting ACS:~SM`09:`1F', Vote.VoteACS);
      '3': inputdefault('~SM`07Enter add answer ACS:~SM`09:`1F', Vote.AddACS);
      'A':
        if Vote.NumAns < numvoteas then
        begin
          AnswerText := '';
          input('~SM`07Enter new answer (60 chars max), <ENTER> to abort:~SM`09:`1F', AnswerText, 60, 0, 2);
          if AnswerText <> '' then
          begin
            Inc(Vote.NumAns);
            AnswerNo := Vote.NumAns;
            Vote.Answer[AnswerNo].Desc := AnswerText;
            Vote.Answer[AnswerNo].NumRes := 0;
            Reinitialize := True;
          end;
        end;
      'I':
        if Vote.NumAns < numvoteas then
          if iniq('`09Insert before answer (~&1-~&2): `0B', AnswerNo, 1, Vote.NumAns + 1) then
          begin
            AnswerText := '';
            input('~SM`07Enter new answer (60 chars max), <ENTER> to abort:~SM`09:`1F', AnswerText, 60, 0, 2);
            if AnswerText <> '' then
            begin
              for I := Vote.NumAns downto AnswerNo do
                Vote.Answer[I + 1] := Vote.Answer[I];
              Vote.Answer[AnswerNo].Desc := AnswerText;
              Vote.Answer[AnswerNo].NumRes := 0;
              Inc(Vote.NumAns);
              Reinitialize := True;
            end;
          end;
      'D':
        if Vote.NumAns > 0 then
          if iniq('`09Delete which answer (~&1-~&2): `0B', AnswerNo, 1, Vote.NumAns) then
          begin
            for I := AnswerNo to Vote.NumAns - 1 do
              Vote.Answer[I] := Vote.Answer[I + 1];
            Vote.Answer[Vote.NumAns].Desc := '';
            Vote.Answer[Vote.NumAns].NumRes := 0;
            Dec(Vote.NumAns);
            Reinitialize := True;
          end;
      'M':
        if Vote.NumAns > 0 then
          if iniq('`09Modify which answer (~&1-~&2): `0B', AnswerNo, 1, Vote.NumAns) then
          begin
            AnswerText := Vote.Answer[AnswerNo].Desc;
            input('~SM`07Enter new answer (60 chars max), <ENTER> to abort:~SM`09:`1F', AnswerText, 60, 0, 2);
            if AnswerText <> Vote.Answer[AnswerNo].Desc then
            begin
              Vote.Answer[AnswerNo].NumRes := 0;
              Vote.Answer[AnswerNo].Desc := AnswerText;
              Reinitialize := pynq('`0CRe-initialize vote? [~&Y]: `0B', False);
            end;
          end;
    end;
    if Vote.NumAns = 0 then
    begin
      Vote.Active := False;
      Reinitialize := False;
    end;
  until HangUp or (Key = 'Q');
  if Reinitialize then
  begin
    for AnswerNo := 1 to numvoteas do
      Vote.Answer[AnswerNo].NumRes := 0;
    Vote.NumUsers := 0;
    Vote.InitDate := ltime;
  end;
  OpenFile(VoteFile, 65, SizeOf(VoteRec));
  Seek(VoteFile, Index - 1);
  Write(VoteFile, Vote);
  Close(VoteFile);
end;

{ Initialize votes and update Vote.Active. }
procedure initvotes;
var
  Key: Char;  { Key for initvotes }
  Dest, Index: Byte;  { Dest and index for initvotes }
  Vote: VoteRec;  { Data written to VoteFile }
begin
  OpenFile(VoteFile, 65, SizeOf(VoteRec));
  if FileSize(VoteFile) < numvoteqs then
  begin
    FillChar(Vote, SizeOf(Vote), 0);
    Seek(VoteFile, FileSize(VoteFile));
    Vote.Active := False;
    Vote.Question := '<< No Question >>';
    Vote.Answer[0].Desc := 'No Comment';
    while FileSize(VoteFile) - 1 < numvoteqs do
      Write(VoteFile, Vote);
  end;
  Close(VoteFile);
  Key := #0;
  repeat
    if Key <> '?' then
    begin
      sysophead('Voting Question Manager');
      sprint('`09## Act Voting Question');
      sprint('-- --- ---------------------------------------------------------------------');
      Index := 0;
      abort := False;
      while (Index < numvoteqs) and not abort and not HangUp do
      begin
        OpenFile(VoteFile, 64, SizeOf(VoteRec));
        Seek(VoteFile, Index);
        Read(VoteFile, Vote);
        Close(VoteFile);
        if Vote.Question <> '' then
          print('`0B' + mn(Index + 1, 3) + '`0C' +
                         mln(syn(Vote.Active), 4) +
                         '`0E' + mln(Vote.Question, 70));
        Inc(Index);
      end;
    end;
    nl;
    lprompt('`09Voting question manager (?=Help) : `0B');
    onek(Key, 'QCDIM?'#13);
    nl;
    case Key of
      '?':
        begin
          keyprompt(18, 11, #13'Redisplay', 'Quit');
          keyprompt(18, 11, 'Copy question', 'Insert question');
          keyprompt(18, 11, 'Delete question', 'Modify question');
        end;
      'C':
        if iniq('`09Copy which question (~&1-~&2): `0B', Index, 1, numvoteqs) then
        begin
          OpenFile(VoteFile, 64, SizeOf(VoteRec));
          Seek(VoteFile, Index - 1);
          Read(VoteFile, Vote);
          Close(VoteFile);
          if Vote.Question = '' then
            pausemsg('`0CVoting question does not exist.')
          else if iniq('`09Insert at which question (~&1-~&2): `0B', Dest, 1, numvoteqs) then
          begin
            OpenFile(VoteFile, 64, SizeOf(VoteRec));
            Seek(VoteFile, Dest - 1);
            Read(VoteFile, Vote);
            Close(VoteFile);
            if Vote.Question = '' then
            begin
              OpenFile(VoteFile, 66, SizeOf(VoteRec));
              Seek(VoteFile, Index - 1);
              Read(VoteFile, Vote);
              Seek(VoteFile, Dest - 1);
              Write(VoteFile, Vote);
              Close(VoteFile);
            end
            else
              pausemsg('`0CVoting question already exists.');
          end;
        end;
      'D':
        if iniq('`09Delete which question (~&1-~&2): `0B', Index, 1, numvoteqs) then
        begin
          OpenFile(VoteFile, 64, SizeOf(VoteRec));
          Seek(VoteFile, Index - 1);
          Read(VoteFile, Vote);
          Close(VoteFile);
          if Vote.Question = '' then
            pausemsg('`0CVoting question does not exist.')
          else
          begin
            nl;
            sprint('`07Selected question: `0E' + Vote.Question);
            if pynq('`0CDelete this? [~&Y]: `0B', False) then
            begin
              FillChar(Vote, SizeOf(Vote), 0);
              Vote.Question := '';
              OpenFile(VoteFile, 65, SizeOf(VoteRec));
              Seek(VoteFile, Index - 1);
              Write(VoteFile, Vote);
              Close(VoteFile);
            end;
          end;
        end;
      'I':
        if iniq('`09Insert which question (~&1-~&2): `0B', Index, 1, numvoteqs) then
        begin
          OpenFile(VoteFile, 64, SizeOf(VoteRec));
          Seek(VoteFile, Index - 1);
          Read(VoteFile, Vote);
          Close(VoteFile);
          if Vote.Question = '' then
          begin
            FillChar(Vote, SizeOf(Vote), 0);
            Vote.Question := '<< New Voting Question >>';
            Vote.Answer[0].Desc := 'No Comment';
            OpenFile(VoteFile, 65, SizeOf(VoteRec));
            Seek(VoteFile, Index - 1);
            Write(VoteFile, Vote);
            Close(VoteFile);
          end
          else
            pausemsg('`0CVoting question already exists.');
        end;
      'M':
        if iniq('`09Modify which question (~&1-~&2): `0B', Index, 1, numvoteqs) then
        begin
          OpenFile(VoteFile, 64, SizeOf(VoteRec));
          Seek(VoteFile, Index - 1);
          Read(VoteFile, Vote);
          Close(VoteFile);
          if Vote.Question <> '' then
            editvote(Index)
          else
            pausemsg('`0CVoting question does not exist.');
        end;
    end;
  until HangUp or (Key = 'Q');
end;

{ Add vote and update Slot. }
procedure addvote;
var
  I, Slot: Integer;  { I and slot for addvote }
  Vote: VoteRec;  { Data read from VoteFile }
begin
  Slot := -1;
  for I := 1 to numvoteqs do
  begin
    OpenFile(VoteFile, 64, SizeOf(VoteRec));
    Seek(VoteFile, I - 1);
    Read(VoteFile, Vote);
    Close(VoteFile);
    if Vote.Question = '' then
      Slot := I;
    if Slot <> -1 then
      Break;
  end;
  if Slot >= 0 then
  begin
    FillChar(Vote, SizeOf(Vote), 0);
    Vote.Question := '<< User adding voting question >>';
    Vote.Active := False;
    OpenFile(VoteFile, 17, SizeOf(VoteRec));
    Seek(VoteFile, Slot - 1);
    Write(VoteFile, Vote);
    Close(VoteFile);

    Vote.Question := '';
    Vote.Answer[0].Desc := 'No Comment';
    input(LangStr(1831), Vote.Question, 75, 0, 6);
    if Vote.Question <> '' then
    begin
      for I := 1 to numvoteas do
      begin
        input(LangStr(1832), Vote.Answer[I].Desc, 60, 0, 6);
        if Vote.Answer[I].Desc = '' then
          Break
        else
          Inc(Vote.NumAns);
      end;
      if Vote.NumAns = 0 then
        Vote.Question := ''
      else
      begin
        if not pynq(LangStr($72A), True) then
          Vote.AddACS := '%';
        if pynq(LangStr(1833), True) then
        begin
          Vote.Active := True;
          Vote.InitDate := ltime;
          sl1('Added voting question:');
          sl1('`0C' + Vote.Question + '`07');
          for I := 1 to Vote.NumAns do
            sl1('    ' + mnr(I, 2) + '. `0B' +
                           Vote.Answer[I].Desc + '`07');
        end
        else
          Vote.Question := '';
      end;
    end;

    OpenFile(VoteFile, 17, SizeOf(VoteRec));
    Seek(VoteFile, Slot - 1);
    Write(VoteFile, Vote);
    Close(VoteFile);
  end;
end;

end.
