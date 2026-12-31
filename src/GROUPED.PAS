unit GroupEd;

{ Overlay 25: Group Manager (GROUPS.DAT editor). }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common, Common3;

procedure groupedit;

implementation
uses ARCEDIT, SYSOP21;


{ Update cmd and abort during groupedit. }
procedure groupedit;
var
  cmd, c1, c2: Char;  { Command, c1 and c2 for groupedit }
  s: String[40];
begin
  OpenFile(GroupFile, 64, SizeOf(confrec));
  Read(GroupFile, Groups);
  Close(GroupFile);
  cmd := ' ';
  repeat
    if cmd <> '?' then
    begin
      abort := False;
      sysophead('Group Manager');
      sprint('`09Tag Title                                    ACS                  Visible');
      sprint('--- ---------------------------------------- -------------------- -------');
      for c1 := '@' to 'Z' do
        with Groups[c1] do
          if name <> '' then
            print('`0B ' + c1 + '  `0E' + mln(name, 40) + ' `0A' +
              mln(acs, 20) + ' `0C' + syn(visible));
    end;
    nl;
    lprompt('`09Group manager (?=Help): `0B');
    onek(cmd, 'Q?CDIM'^M);
    nl;
    case cmd of
      '?':
        begin
          keyprompt(20, 11, ^M'Redisplay', 'Quit');
          keyprompt(20, 11, 'Copy group', 'Insert group');
          keyprompt(20, 11, 'Delete group', 'Modify group');
        end;
      'C':
        begin
          lprompt('`09Copy which group (@,A-Z)? `0B');
          onek(c1, '@ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
          if c1 in ['@'..'Z'] then
            if Groups[c1].name = '' then
              pausemsg('`0CGroup does not exist.')
            else
            begin
              lprompt('`09Copy to which group (A-Z)? `0B');
              onek(c2, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
              if c2 in ['A'..'Z'] then
                if Groups[c2].name <> '' then
                  pausemsg('`0CGroup already exists.')
                else
                  Groups[c2] := Groups[c1];
            end;
        end;
      'I':
        begin
          lprompt('`09Insert which group (A-Z)? `0B');
          onek(c1, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
          if c1 in ['A'..'Z'] then
            if Groups[c1].name <> '' then
              pausemsg('`0CGroup already exists.')
            else
            begin
              Groups[c1].name := '<< New group >>';
              Groups[c1].acs := 's20';
              Groups[c1].visible := False;
            end;
        end;
      'D':
        begin
          lprompt('`09Delete which group (A-Z)? `0B');
          onek(c1, 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
          if c1 in ['A'..'Z'] then
            if Groups[c1].name = '' then
              pausemsg('`0CGroup does not exist.')
            else
            begin
              nl;
              sprint('`07Selected group: `0E' + Groups[c1].name);
              if pynq('`0CDelete this? [~&Y]: `0B', False) then
                Groups[c1].name := '';
            end;
        end;
      'M':
        begin
          lprompt('`09Modify which group (@,A-Z)? `0B');
          onek(c1, '@ABCDEFGHIJKLMNOPQRSTUVWXYZ'^M);
          if c1 in ['@'..'Z'] then
            if Groups[c1].name = '' then
              pausemsg('`0CGroup does not exist.')
            else
            begin
              s := Groups[c1].name;
              input('~SM`09Enter group name: `0E', s, 40, 0, 2);
              if s <> '' then Groups[c1].name := s;
              nl;
              if c1 <> '@' then
              begin
                inputdefault('`07Enter group ACS:~SM`09:`1F', Groups[c1].acs);
                nl;
              end;
              Groups[c1].visible := pynq('`0CVisible w/o ACS? [~&Y]: `0B', False);
            end;
        end;
    end;
  until (cmd = 'Q') or HangUp;
  OpenFile(GroupFile, 65, SizeOf(confrec));
  Write(GroupFile, Groups);
  Close(GroupFile);
  if curconf <> '@' then
    if Groups[curconf].name = '' then curconf := '@';
  if Config.compressbases and useron then newcomptables;
end;

end.
