unit MENUS2;

{ Overlay 16: menu display.  Command visibility, the menu prompt, menu titles,
  the generic (column) command listing with TITLE sub-title commands, and the
  menu help/tutorial display.  Matches the role of the Telegard 2.5 and Renegade MENUS2 generic
  menu code (menur/cmdr/noc). }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Common;

function oksecurity(i: Integer; var visible: Boolean): Boolean;
procedure genericmenu(mode: Byte);
procedure showthismenu;
procedure dotitles(done: Boolean);
procedure menuprompt;

implementation
uses FILETEST, LOGON2;


{ Command i is visible/usable by the current user. }
{ Update visible during oksecurity. }
function oksecurity(i: Integer; var visible: Boolean): Boolean;
begin
  oksecurity := False;
  if cmdr^[i].viewtype = 1 then visible := True;
  if not aacs(cmdr^[i].acs) then Exit;
  oksecurity := True;
end;

{ Menu prompt. }
{ Update lil during menuprompt. }
procedure menuprompt;
begin
  if not (nomenuprompt in menur.menuflags) then
  begin
    lil := 0;
    nl;
    if ltime - lastnodechk >= Config.nodecheck then
      if checknodemsg(NodeNumber) then nl;
    if autotime in menur.menuflags then lprintn(386);
    lprompt(menur.prompt);
  end;
end;

{ Menu titles. }
{ Call lprintacr from dotitles. }
procedure dotitles(done: Boolean);
var
  i: Integer;
begin
  for i := 1 to 3 do
    if menur.menutitle[i] <> '' then
    begin
      if not done then
      begin
        done := True;
        nl;
      end;
      if dontcenter in menur.menuflags then
        lprintacr(mci(menur.menutitle[i]))
      else
        lprintacr(centre(mci(menur.menutitle[i]), 78));
    end;
end;

{ Generic menu: mode 2 lists short descriptions in columns, otherwise long
  descriptions one per line. }
{ Update abort and acsok during genericmenu. }
procedure genericmenu(mode: Byte);
var
  cols: array[1..3] of Byte;  { Cols table for genericmenu }
  colwidth, ncols, cnt: Byte;  { Colwidth, ncols and count for genericmenu }
  vis, acsok: Boolean;  { Vis and acsok flag for genericmenu }
  i, p: Integer;

  { Call Insert for genericmenu. }
  function fmt(keys, desc, s: astr; ok: Boolean): astr;
  begin
    p := Pos(allcaps(keys), allcaps(s));
    if ((Pos('`', desc) = 0) and (p <> 0)) and (Pos('|', desc) = 0) then
    begin
      Insert(colorcode(cols[3]), s, Length(keys) + p + 1);
      Insert(colorcode(cols[1]), s, Length(keys) + p);
      if ok then Insert(colorcode(cols[2]), s, p);
      if p <> 1 then Insert(colorcode(cols[1]), s, p - 1);
    end;
    fmt := colorcode(cols[3]) + s;
  end;

  { Advance the counter for genericmenu. }
  function field(s: String; n: Integer): String;
  var
    i, j: Integer;
  begin
    i := 1;
    while (i < n) and (s <> '') do
    begin
      j := Pos(';', s);
      if j <> 0 then
        s := Copy(s, j + 1, Length(s) - j)
      else
        s := '';
      Inc(i);
    end;
    while Pos(';', s) <> 0 do
      s := Copy(s, 1, Pos(';', s) - 1);
    field := s;
  end;

  { Set cols and update ncols. }
  procedure setcols(n: Byte);
  begin
    ncols := n;
    case ncols of
      1: colwidth := 78;
      2: colwidth := 39;
      3: colwidth := 26;
      4: colwidth := 19;
      5: colwidth := 15;
      6: colwidth := 13;
      7: colwidth := 11;
    end;
    if ncols * colwidth >= ThisUser.linelen then
      ncols := ThisUser.linelen div colwidth;
  end;

  { Handle options using field and cols. }
  procedure options(s: String);
  var
    t: String;
  begin
    t := field(s, 1);
    if t <> '' then cols[1] := value(t);
    t := field(s, 2);
    if t <> '' then cols[2] := value(t);
    t := field(s, 3);
    if t <> '' then cols[3] := value(t);
    t := field(s, 4);
    if t <> '' then setcols(value(t));
  end;

begin
  for i := 1 to 3 do cols[i] := menur.colours[i];
  abort := False;
  if clrscrbefore in menur.menuflags then
  begin
    cls;
    nl;
    nl;
  end;
  dotitles(False);
  nl;
  setcols(menur.columns);
  cnt := 0;
  for i := 1 to noc do
  begin
    acsok := oksecurity(i, vis);
    if ((cmdr^[i].viewtype = 1) or acsok) and (cmdr^[i].viewtype <> 2) then
      if cmdr^[i].keys = 'TITLE' then
      begin
        if cnt <> 0 then nl;
        if dontcentersub in menur.menuflags then
          lprintacr(mci(cmdr^[i].ldesc))
        else
          lprintacr(centre(mci(cmdr^[i].ldesc), 78));
        cnt := 0;
        if cmdr^[i].options <> '' then options(cmdr^[i].options);
      end
      else
      begin
        if (mode = 2) and (cmdr^[i].sdesc <> '') then
        begin
          Inc(cnt);
          if not abort then
            sprompt(mln(fmt(cmdr^[i].keys, cmdr^[i].sdesc,
              mci(cmdr^[i].sdesc), acsok), colwidth));
          wkey;
          if cnt = ncols then
          begin
            if not abort then nl;
            cnt := 0;
          end;
        end;
        if (mode <> 2) and (cmdr^[i].ldesc <> '') then
          print(fmt(cmdr^[i].keys, cmdr^[i].ldesc,
            mci(cmdr^[i].ldesc), acsok));
      end;
  end;
  if cnt <> 0 then nl;
end;

{ Menu help: the display file (help level 2) or tutorial file (level 3),
  trying the SL-specific name first; falls back to the generic menu. }
{ Show thismenu and update inhelp. }
procedure showthismenu;
var
  s: String[25];
begin
  inhelp := True;
  case chelplevel of
    2:
      begin
        PrintfOk := True;
        s := menur.dispfile;
        if s <> '' then
        begin
          s := substitute(s, '@S', cstrl(ThisUser.sl));
          printf(s);
          if PrintfOk then
          begin
            s := menur.dispfile;
            s := substitute(s, '@S', '');
            printf(s);
          end;
        end;
      end;
    3:
      begin
        PrintfOk := True;
        s := menur.helpfile;
        if s <> '' then
        begin
          s := substitute(s, '@S', cstrl(ThisUser.sl));
          printf(s);
          if PrintfOk then
          begin
            s := menur.helpfile;
            s := substitute(s, '@S', '');
            printf(s);
          end;
        end;
      end;
  end;
  if (chelplevel >= 2) and (chelplevel <= 3) and PrintfOk then
    genericmenu(chelplevel);
  inhelp := False;
end;

end.
