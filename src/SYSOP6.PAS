unit Sysop6;

{ EVENTS.DAT editor, derived from the Telegard 2.5 SYSOP6 event editor. }
{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

uses Common;

const
  EventDayNames: String[7] = 'SMTWTFS';

function dactiv(LongForm: Boolean; Days: Byte; IsMonthly: Boolean): String;
function schedt(LongForm: Boolean; EventType: Char): String;
function availstr(Available: Boolean; S: String): String;
procedure eem(Index: Integer);
procedure eventedit;

implementation

uses
  GROUPED, Common3, Sysop21;

{ Evaluate dactiv using IsMonthly and cstrl. }
function dactiv(LongForm: Boolean; Days: Byte; IsMonthly: Boolean): String;
var
  S: String;
  I: Integer;
begin
  if IsMonthly then
  begin
    S := cstrl(Days);
    if LongForm then S := S + ' (monthly)'
    else S := 'Day ' + S;
  end
  else
  begin
    S[0] := #7;
    for I := 0 to 6 do
      if Days and (1 shl (6 - I)) <> 0 then S[I + 1] := EventDayNames[I + 1]
      else S[I + 1] := '-';
  end;
  if not LongForm then S := mln(S, 7);
  dactiv := S;
end;

{ Evaluate schedt using EventType and LongForm. }
function schedt(LongForm: Boolean; EventType: Char): String;
begin
  case EventType of
    'A': if LongForm then schedt := 'Login ACS Restriction (A)' else schedt := 'ACS ';
    'C': if LongForm then schedt := 'Chat Allowance (C)' else schedt := 'Chat';
    'E': if LongForm then schedt := 'Errorlevel Exit (E)' else schedt := 'Exit';
    'O': if LongForm then schedt := 'OS Command Shell (O)' else schedt := 'OS  ';
  end;
end;

{ Evaluate availstr using Available. }
function availstr(Available: Boolean; S: String): String;
begin
  if Available then availstr := S
  else availstr := '`0EN/A';
end;

{ Update Key and Flags during eem. }
procedure eem(Index: Integer);
var
  Key: Char;  { Key for eem }
  S: String;
  ErrorLevel: Byte;  { Error level from value }
  I: Integer;
begin
  Key := ' ';
  while (Key <> 'Q') and (not HangUp) do
    with EventList^[Index] do
    begin
      sysophead('Event Manager - Editing #' + cstrl(Index));
      printopt('A. Active          ', syn(active in Flags));
      printopt('B. Description     ', Desc);
      printopt('C. Event type      ', schedt(True, EType));
      printopt('D. Execute time    ', zeropad(ExecTime div 60, 2) +
        ':' + zeropad(ExecTime mod 60, 2));
      printopt('E. Duration time   ', availstr(EType in ['A','C'],
        cstrl(Duration) + ' minutes'));
      printopt('F. Options         ', availstr(EType in ['A','E','O'], ExecData));
      printopt('G. Days active     ', dactiv(True, ExecDays, monthly in Flags));
      printopt('H. Busy during     ', availstr(EType in ['E','O'],
        syn(busyduring in Flags)));
      printopt('I. Forced          ', availstr(EType in ['E','O'],
        syn(forced in Flags)));
      printopt('J. Last activity   ', availstr(EType in ['E','O'], etime(LastExec)));
      printopt('   Next Schedule   ', '`09' + etime(eventtime(Index)));
      printopt('K. Nodes           ', availstr(Config.MultiNode,
        aonoff(Node = 0, 'All', 'Node ' + cstrl(Node))));
      getselection(Key, 'QABCDEFGHIJK'#13);
      case Key of
        'A':
          if active in Flags then Flags := Flags - [active]
          else Flags := Flags + [active];
        'K':
          if Config.MultiNode then
            inw('`09Enter affected node (0-255,0=All): `1F', Integer(Node), 0, 255);
        'B':
          begin
            S := Desc;
            input('`09Enter event description: `1F', S, 30, 0, 0);
            if S <> '' then Desc := S;
          end;
        'C':
          begin
            keyprompt(18, 11, 'ACS Restriction', 'Errorlevel Exit');
            keyprompt(18, 11, 'Chat Allowance', 'OS Command Shell');
            nl;
            lprompt('`09New event type? [ACEO] : `0B');
            onek(Key, 'QACOE'#13);
            if Pos(Key, 'ACOE') <> 0 then
              if Key <> EType then
              begin
                EType := Key;
                ExecData := '';
                Duration := 0;
                LastExec := ltime;
                if Key in ['A','C'] then
                begin
                  Flags := Flags - [busyduring, forced];
                  LastExec := 0;
                end;
              end;
          end;
        'D': inputtime('`07Enter event starting:', ExecTime);
        'E':
          if EType in ['A','C'] then
            inw('`09Enter event duration in minutes (0-1440): `1F', Integer(Duration), 0, 1440);
        'F':
          if EType in ['A','E','O'] then
          begin
            sprint('`0EACS Login   ACS string for login during event');
            sprint('OS Shell    OS command line');
            sprint('External    ERRORLEVEL to shutdown BBS and exit');
            nl;
            case EType of
              'A': inputdefault('`07Enter login restriction ACS:~SM`09:`1F', ExecData);
              'O': input('`09Enter command line: `1F', ExecData, 40, 0, 0);
              'E':
                begin
                  ErrorLevel := value(ExecData);
                  ini('`09Enter errorlevel for exit (0-255): `1F', ErrorLevel, 0, 255);
                  ExecData := cstrl(ErrorLevel);
                end;
            end;
          end;
        'G':
          begin
            if monthly in Flags then Key := 'M' else Key := 'W';
            lprompt('`09[W]eekly or [M]onthly? [' + Key + '] : `0B');
            onek(Key, 'QWM'#13);
            if Key = 'M' then
            begin
              if not (monthly in Flags) then ExecDays := 1;
              Flags := Flags + [monthly];
              nl;
              ini('`09Enter day of the month for event (1-28): `1F', ExecDays, 1, 28);
            end;
            if Key = 'W' then
            begin
              if monthly in Flags then ExecDays := $7F;
              Flags := Flags - [monthly];
              nl;
              sprint('`0EMark active by entering an "X" under days.');
              lprint('`09[SMTWTFS]');
              S := '';
              inputmain('`09:`1F', S, [' ', 'X'], 0, 7, 1, 0);
              if S <> '' then
              begin
                ExecDays := 0;
                for I := 1 to Length(S) do
                  if S[I] = 'X' then Inc(ExecDays, 1 shl (7 - I));
              end;
            end;
          end;
        'H':
          if EType in ['E','O'] then
            if busyduring in Flags then Flags := Flags - [busyduring]
            else Flags := Flags + [busyduring];
        'I':
          if EType in ['E','O'] then
            if forced in Flags then Flags := Flags - [forced]
            else Flags := Flags + [forced];
        'J':
          if EType in ['E','O'] then
            inputdatetime('`09Enter last event execution (~VD): `1F', LastExec, True, True);
      end;
    end;
end;

{ Update Key and Desc during eventedit. }
procedure eventedit;
var
  I: Integer;
  Destination, Index, Reserved: Byte;  { Destination, index and reserved for eventedit }
  Key: Char;  { Key for eventedit }
  ReservedAfterKey: Byte; { Original frame slot. }
begin
  Key := ' ';
  while (Key <> 'Q') and (not HangUp) do
    repeat
      if Key <> '?' then
      begin
        sysophead('Event Manager');
        sprint('`09## Act Description          Fl Type Time  Len  Days    N#  Options');
        sprint('-- --- -------------------- -- ---- ----- ---- ------- --- --------------------');
        for I := 1 to 15 do
          with EventList^[I] do
            if Desc <> '' then
              sprint('`0B' + mn(I, 2) + ' ' +
                mln(syn(active in Flags), 3) + ' `0E' +
                mln(Desc, 20) + ' `0A' +
                aonoff(busyduring in Flags, 'B', '-') +
                aonoff(forced in Flags, 'F', '-') + ' `0B' +
                schedt(False, EType) + ' ' +
                zeropad(ExecTime div 60, 2) + ':' +
                zeropad(ExecTime mod 60, 2) + ' ' +
                mln(availstr(EType in ['A','C'], cstrl(Duration)), 4) + ' `0B' +
                dactiv(False, ExecDays, monthly in Flags) + ' `0A' +
                mln(aonoff(Node = 0, 'All', cstrl(Node)), 3) + ' ' +
                availstr(EType in ['A','E','O'], mln(ExecData, 20)));
      end;
      nl;
      lprompt('`09Event manager (?=Help) : `0B');
      onek(Key, 'Q?IDCM'#13);
      nl;
      case Key of
        '?':
          begin
            keyprompt(18, 11, #13'Redisplay', 'Quit');
            keyprompt(18, 11, 'Copy event', 'Insert event');
            keyprompt(18, 11, 'Delete event', 'Modify event');
          end;
        'C':
          if iniq('`09Copy which event (~&1-~&2): `0B', Index, 1, 15) then
            if EventList^[Index].Desc = '' then pausemsg('`0CEvent does not exist.')
            else if iniq('`09Insert at which event (~&1-~&2): `0B', Destination, 1, 15) then
              if EventList^[Destination].Desc = '' then EventList^[Destination] := EventList^[Index]
              else pausemsg('`0CEvent already exists.');
        'D':
          if iniq('`09Delete which event (~&1-~&2): `0B', Index, 1, 15) then
            if EventList^[Index].Desc = '' then pausemsg('`0CEvent does not exist.')
            else with EventList^[Index] do
            begin
              nl;
              sprint('`07Selected event: `0E' + Desc);
              if pynq('`0CDelete this? [~&Y]: `0B', False) then
              begin
                Desc := '';
                Flags := [];
                EType := 'E';
                ExecData := '';
                ExecTime := 0;
                Duration := 0;
                ExecDays := 0;
                LastExec := 0;
              end;
            end;
        'I':
          if iniq('`09Insert which event (~&1-~&2): `0B', Index, 1, 15) then
            if EventList^[Index].Desc = '' then
              with EventList^[Index] do
              begin
                Desc := '<< New Event >>';
                Flags := [];
                ExecData := '';
                ExecTime := 0;
                Duration := 0;
                LastExec := 0;
                EType := 'E';
                ExecDays := 127;
              end
            else pausemsg('`0CEvent already exists.');
        'M':
          if iniq('`09Modify which event (~&1-~&2): `0B', Index, 1, 15) then
            if EventList^[Index].Desc = '' then pausemsg('`0CEvent does not exist.')
            else eem(Index);
      end;
    until (Key = 'Q') or HangUp;
  OpenFile(EventFile, 65, SizeOf(EventRec));
  Write(EventFile, EventList^);
  Close(EventFile);
end;

end.
