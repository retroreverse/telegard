{$A+,B+,F+,G-,I-,O-,R-,S-,V-}

unit strutil;

{ Output primitives: colour codes, ANSI parsing, prompts and language
  string display.  Replaces TG2.5's ANSI.SYS-based output with a built-in
  ANSI parser.  Routine names are reconstructions (no 3.01 source survives);
  they follow the TG2.5 COMMON names where the behaviour matches. }

interface

uses Crt, Common;

const
  savattr: Byte = 7;
  ansicol: array[0..7] of Byte = (0, 4, 2, 6, 1, 5, 3, 7);
  ansichars: array[0..7] of Char = '04261537';

function ParseAnsi(i: Integer; s: String): Integer;
procedure avtcolor(b: Byte);
procedure ansiattr(attr: Byte);
procedure outkey(c: Char);
procedure printacr(s: String);
procedure center(s: String);
procedure printbox(s: String);
function okansi: Boolean;
function okavatar: Boolean;
procedure nl;
procedure sprompt(s: String);
procedure sprint(s: String);
procedure print(s: String);
procedure nlpause;
procedure statline(s: String);
function keystr(w, a: Byte; s: String): String;
procedure keyprompt(w, a: Byte; s1, s2: String);
procedure cls;
procedure lprompt(s: String);
procedure lprint(s: String);
procedure lprintacr(s: String);
procedure lpromptn(n: Word);
procedure lprintn(n: Word);

implementation
uses SCRIPT;

var
  savcy, savcx: Byte;  { Savcy and savcx }
  lastprompt: String;  { Lastprompt in STRUTIL }


{ Compute j + 1 for the caller. }
function ParseAnsi(i: Integer; s: String): Integer;
var
  n, y, x, maxy, maxx, j: Integer;  { N through j for ParseAnsi }
  c: Char;
  seq: String;  { Seq for ParseAnsi }
  attr: Byte;  { Attribute for ParseAnsi }

  { Retrieve number. }
  procedure getnum(var n: Integer);
  begin
    if s[i] in ['0'..'9'] then n := 0 else n := 1;
    while (s[i] in ['0'..'9']) and (length(s) >= i) do
    begin
      n := n * 10 + (ord(s[i]) - 48);
      inc(i);
    end;
    while (s[i] = ';') and (length(s) >= i) do inc(i);
  end;

begin
  maxy := Hi(WindMax) - Hi(WindMin) + 1;
  maxx := Lo(WindMax) - Lo(WindMin) + 1;
  attr := TextAttr;
  seq := #27'[';
  inc(i);
  j := i;
  c := s[j];
  while ((c in ['0'..'9']) or (c = ';')) and (length(s) > i) do
  begin
    seq := seq + c;
    inc(j);
    c := s[j];
  end;
  c := s[j];
  seq := seq + c;
  case c of
    'H', 'F':
      begin
        getnum(y);
        getnum(x);
        GotoXY(x, y);
      end;
    'A':
      begin
        getnum(n);
        y := WhereY - n;
        if y < 1 then y := 1;
        GotoXY(WhereX, y);
      end;
    'B':
      begin
        getnum(n);
        y := WhereY + n;
        if y > maxy then y := maxy;
        GotoXY(WhereX, y);
      end;
    'C':
      begin
        getnum(n);
        x := WhereX + n;
        if x > maxx then x := maxx;
        GotoXY(x, WhereY);
      end;
    'D':
      begin
        getnum(n);
        x := WhereX - n;
        if x < 1 then x := 1;
        GotoXY(x, WhereY);
      end;
    's':
      begin
        savcx := WhereX;
        savcy := WhereY;
      end;
    'u': GotoXY(savcx, savcy);
    'J': ClrScr;
    'K': ClrEol;
    'm':
      begin
        while (s[i] <> 'm') and (length(s) >= i) do
        begin
          getnum(n);
          case n of
            0: attr := 7;
            1: attr := attr or 8;
            2: attr := attr and $F7;
            5, 6: attr := attr or $80;
            30..37: attr := (attr and $F8) or ansicol[n - 30];
            40..47: attr := (attr and $8F) or (ansicol[n - 40] shl 4);
          end;
        end;
        lcolor(attr);
      end;
  end;
  if outcom then pr1(seq);
  ParseAnsi := j + 1;
end;

{ Call pr1 from avtcolor. }
procedure avtcolor(b: Byte);
begin
  pr1(#22#1 + chr(b and $7F));
  if (b and $80) <> 0 then pr1(#22#2);
end;

{ Update changed and curco during ansiattr. }
procedure ansiattr(attr: Byte);
var
  s: String;
  changed: Boolean;  { Tracks pending edits }

  { Update changed for ansiattr. }
  procedure add(c: String);
  begin
    if (s[length(s)] <> ';') and (s[length(s)] <> '[') then s := s + ';';
    s := s + c;
    changed := True;
  end;

begin
  changed := False;
  if ((not attr) and curco and $88) <> 0 then
  begin
    s := #27'[0';
    curco := 7;
  end
  else
    s := #27'[';
  if (attr and 7) <> (curco and 7) then add('3' + ansichars[attr and 7]);
  if (attr and $70) <> (curco and $70) then add('4' + ansichars[(attr shr 4) and 7]);
  if (attr and $80) <> 0 then add('5');
  if (attr and 8) <> 0 then add('1');
  if not changed then add('3' + ansichars[attr and 7]);
  s := s + 'm';
  pr1(s);
end;

{ Update lil and savattr during outkey. }
procedure outkey(c: Char);
var
  old: Byte;  { Old for outkey }
begin
  case c of
    #7:
      begin
        if outcom then sendcom1(c);
        if wantout and (spd = 'KB') and audiohours then write(c);
        Exit;
      end;
    #8: if pap > 0 then dec(pap);
    #10:
      if not inchat then
      begin
        if wantout then write(c);
        if outcom then sendcom1(c);
        inc(lil);
        if (ThisUser.pagelen - 1 <= lil) then
          if (pausemode <> 1) or (pause in ThisUser.flags) then pausescr;
        Exit;
      end
      else
        lil := 0;
    #12:
      begin
        lil := 0;
        cls;
        Exit;
      end;
    #11:
      begin
        savattr := TextAttr;
        Exit;
      end;
    #14:
      begin
        setc(savattr);
        Exit;
      end;
    #19:
      begin
        old := pausemode;
        pausemode := 1;
        pausescr;
        pausemode := old;
        Exit;
      end;
    #18:
      begin
        lil := 0;
        Exit;
      end;
    #23:
      begin
        Delay(250);
        Exit;
      end;
    #13: pap := 0;
  end;
  if outcom then sendcom1(c);
  if wantout then write(c);
end;

{ Print acr using wkey. }
procedure printacr(s: String);
begin
  if not abort then
  begin
    sprompt(s);
    wkey;
    if not abort then nl;
  end;
end;

{ Center the supplied text within the available width. }
procedure center(s: String);
var
  j, i: Integer;
begin
  if s[1] = #2 then s := Copy(s, 2, 255) else s := Copy(s, 4, 255);
  i := 0;
  if ThisUser.linelen > lenn(s) then i := (ThisUser.linelen - lenn(s)) div 2;
  for j := 1 to i do outkey(' ');
  printacr(s);
end;

{ Print box and update sattr. }
procedure printbox(s: String);
var
  junk, len, ind: Integer;  { Junk, length and ind for printbox }
  sattr: Byte;  { Sattr for printbox }
begin
  sattr := TextAttr;
  s := Copy(s, 4, 255);
  len := lenn(s) + 4;
  if ThisUser.linelen <= len then ind := 0
  else ind := (ThisUser.linelen - len) div 2;
  if okansi or okavatar then
  begin
    printacr(replicate(' ', ind) + '`09' + #214 + replicate(#196, len - 2) + #183);
    printacr(replicate(' ', ind) + #186 + ' `0B' + s + ' `09' + #186);
    printacr(replicate(' ', ind) + #211 + replicate(#196, len - 2) + #189);
  end
  else
  begin
    printacr(replicate(' ', ind) + '.' + replicate('-', len - 2) + '.');
    printacr(replicate(' ', ind) + '| ' + s + ' |');
    printacr(replicate(' ', ind) + '`' + replicate('-', len - 2) + '''');
  end;
  setc(sattr);
end;

{ Evaluate okansi using ThisUser and ugraphics. }
function okansi: Boolean;
begin
  okansi := (ThisUser.ugraphics = 1) or (ThisUser.fallback = 1);
end;

{ Test the caller's AVATAR graphics setting. }
function okavatar: Boolean;
begin
  okavatar := (ThisUser.ugraphics = 2) or (ThisUser.fallback = 2);
end;

{ Start a new output line. }
procedure nl;
begin
  sprompt(#13#10);
end;

{ Write a caller prompt. }
procedure sprompt(s: String);
var
  i, junk, len: Integer;  { I, junk and length for sprompt }
  c: Char;
  b: Byte;
  cs: String;
begin
  checkhangup;
  if HangUp then Exit;
  if not (okansi or okavatar) then s := stripcolor(s);
  len := length(s);
  i := 1;
  while i <= len do
  begin
    c := s[i];
    inc(i);
    case c of
      '`':
        if i < len then
          if s[i] in ['0'..'9', 'A'..'F'] then
          begin
            cs := s[i];
            inc(i);
            if s[i] in ['0'..'9', 'A'..'F'] then
            begin
              cs := cs + s[i];
              inc(i);
              b := ((Pos(cs[1], '0123456789ABCDEF') - 1) * 16) + (Pos(cs[2], '0123456789ABCDEF') - 1);
              setc(b);
            end
            else
            begin
              outkey('`');
              dec(i);
            end;
          end
          else outkey('`')
        else outkey(c);
      '|':
        if i < len then
          if s[i] in ['0'..'3'] then
          begin
            cs := s[i];
            inc(i);
            if s[i] in ['0'..'9'] then
            begin
              cs := cs + s[i];
              inc(i);
              b := (Pos(cs[1], '0123456789ABCDEF') - 1) * 10 + (Pos(cs[2], '0123456789ABCDEF') - 1);
              if b <= 31 then
              begin
                case b of
                  0..15: b := ((curco div 16) * 16) + b;
                  16..23: b := (curco mod 16) + ((b - 16) * 16);
                  24..31: b := (curco mod 16) + ((b - 24) * 16) + 128;
                end;
                setc(b);
              end
              else
              begin
                outkey('|');
                dec(i, 2);
              end;
            end
            else
            begin
              outkey('|');
              dec(i);
            end;
          end
          else outkey('|')
        else outkey(c);
      #27:
        if i <= len then
          if s[i] = '[' then i := ParseAnsi(i, s) else inc(i);
    else
      outkey(c);
    end;
  end;
  if trapping then write(trapfile, s);
end;

{ Send formatted text to the caller. }
procedure sprint(s: String);
begin
  sprompt(s + #13#10);
end;

{ Call printacr from print. }
procedure print(s: String);
begin
  if not abort then
    if (s <> '') and (Copy(s, 1, 3) = '`#[') then printbox(s)
    else if (s <> '') and ((s[1] = #2) or (Copy(s, 1, 3) = '`#(')) then center(s)
    else printacr(s);
end;

{ Pause output at the line boundary. }
procedure nlpause;
begin
  if not abort then
  begin
    wkey;
    if not abort then nl;
  end;
end;

{ Update lastprompt during statline. }
procedure statline(s: String);
begin
  if s <> '' then
  begin
    s := mci(s);
    if lenn(s) < lenn(lastprompt) then s := s + replicate(' ', lenn(lastprompt) - lenn(s));
    sprompt(s + #13);
    lastprompt := s;
  end
  else
    lastprompt := '';
end;

{ Evaluate keystr using colorcode and Copy. }
function keystr(w, a: Byte; s: String): String;
var
  r: String;  { Result of colorcode }
begin
  case s[1] of
    #13: r := colorcode(a) + '<ENTER>`07:';
    #9: r := colorcode(a) + '<TAB>`07:';
    ' ': r := colorcode(a) + '<SPACE>`07:';
    #27: r := colorcode(a) + '<ESC>`07:';
  else
    r := '`07(' + colorcode(a) + s[1] + '`07)';
  end;
  r := r + Copy(s, 2, 255);
  r := mln(r, w + 2);
  keystr := r;
end;

{ Show the prompt and wait for a key. }
procedure keyprompt(w, a: Byte; s1, s2: String);
begin
  sprompt(keystr(w, a, s1));
  if s2 <> '' then sprompt(keystr(w, a, s2));
  nl;
end;

{ Clear the display. }
procedure cls;
begin
  setc(7);
  if outcom then
    if okansi then pr1(#27'[2J') else pr1(#12);
  if wantout then ClrScr;
  if trapping then writeln(trapfile, #12);
  lil := 0;
end;

{ Display a prompt on the local console. }
procedure lprompt(s: String);
begin
  if s <> '' then
    if (s[1] = '$') or (s[1] = '@') then
      if s[1] = '$' then runscript(Copy(s, 2, 255), True)
      else printf(stripname(Copy(s, 2, 255)))
    else sprompt(mci(s));
end;

{ Write a line to the local display. }
procedure lprint(s: String);
var
  junk: Integer;  { Junk for lprint }
begin
  if s = '' then Exit;
  if (s[1] = '$') or (s[1] = '@') then lprompt(s) else lprompt(s + #13#10);
end;

{ Write a line to the local display. }
procedure lprintacr(s: String);
var
  junk: Integer;  { Junk for lprintacr }
begin
  if s = '' then Exit;
  if (s[1] = '$') or (s[1] = '@') then lprompt(s)
  else if not abort then
  begin
    lprompt(s);
    wkey;
    if not abort then nl;
  end;
end;

{ Display a prompt on the local console. }
procedure lpromptn(n: Word);
begin
  lprompt(LangStr(n));
end;

{ Write a line to the local display. }
procedure lprintn(n: Word);
begin
  lprint(LangStr(n));
end;

end.
