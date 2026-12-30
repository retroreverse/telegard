unit FileCopy;

{ Overlay 53: file move with DOS rename, falling back to a block copy with
  free-space check, optional percent display and the source time stamp. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

uses Dos, Common;

function DosRename(src, dst: String): Boolean;
procedure CopyFileTime(src, dst: String);
procedure CopyFile(var ok, nospace: Boolean; show: Boolean; src, dst: String);
procedure MoveFile(var ok, nospace: Boolean; show: Boolean; src, dst: String);

implementation
uses DOSFILE;


function DosRename(src, dst: String): Boolean;
var
  regs: Registers;
begin
  src := src + #0;
  dst := dst + #0;
  regs.ds := Seg(src[1]);
  regs.dx := Ofs(src[1]);
  regs.es := Seg(dst[1]);
  regs.di := Ofs(dst[1]);
  regs.ax := $5600;
  Intr($21, regs);
  DosRename := regs.flags and 1 = 0;
end;

procedure CopyFileTime(src, dst: String);
var
  regs: Registers;
  fdate, ftime, h: Word;
begin
  src := src + #0;
  dst := dst + #0;
  regs.ds := Seg(src[1]);
  regs.dx := Ofs(src[1]);
  regs.ax := $3D00;
  Intr($21, regs);
  h := regs.ax;
  regs.bx := h;
  regs.ax := $5700;
  Intr($21, regs);
  fdate := regs.dx;
  ftime := regs.cx;
  regs.bx := h;
  regs.ax := $3E00;
  Intr($21, regs);
  regs.ds := Seg(dst[1]);
  regs.dx := Ofs(dst[1]);
  regs.ax := $3D02;
  Intr($21, regs);
  h := regs.ax;
  regs.bx := h;
  regs.cx := ftime;
  regs.dx := fdate;
  regs.ax := $5701;
  Intr($21, regs);
  regs.bx := h;
  regs.ax := $3E00;
  Intr($21, regs);
end;

procedure CopyFile(var ok, nospace: Boolean; show: Boolean; src, dst: String);
var
  fsize, blocks, free, pct, lastpct, total: LongInt;
  buf: array[1..1024] of Byte;
  numread, numwritten: Word;
  f1, f2: file;
  err: Boolean;
begin
  ok := True;
  nospace := False;
  Assign(f1, src);
  OpenFile(f1, $20, 1);
  if IOResult <> 0 then
  begin
    ok := False;
    Exit;
  end;
  fsize := FileSize(f1);
  free := freek(exdrv(dst));
  blocks := fsize div 1024 + 1;
  if blocks >= free then
  begin
    Close(f1);
    nospace := True;
    ok := False;
    Exit;
  end
  else
  begin
    Assign(f2, dst);
    Rewrite(f2, 1);
    if IOResult <> 0 then
    begin
      ok := False;
      Exit;
    end;
    if show then
    begin
      lprompt(LangStr($F) + '  0%');
      lastpct := 0;
      total := 0;
    end;
    total := 0;
    if fsize = 0 then numread := 0 else numread := $400;
    err := False;
    while (numread >= $400) and not err do
    begin
      if show then
      begin
        pct := total * 100 div fsize;
        if pct <> lastpct then
        begin
          lastpct := pct;
          sprompt(#8#8#8#8 + mnr(pct, 3) + '%');
        end;
      end;
      BlockRead(f1, buf, $400, numread);
      Inc(total, numread);
      err := IOResult <> 0;
      if not err then
      begin
        BlockWrite(f2, buf, numread);
        err := IOResult <> 0;
      end;
    end;
    if show then
      lprint(#8#8#8#8 + LangStr($10));
    Close(f2);
    Close(f1);
    CopyFileTime(src, dst);
  end;
end;

procedure MoveFile(var ok, nospace: Boolean; show: Boolean; src, dst: String);
begin
  ok := True;
  nospace := False;
  if DosRename(src, dst) then
  begin
    if show then
      lprint(LangStr($F) + LangStr($10));
  end
  else
  begin
    CopyFile(ok, nospace, show, src, dst);
    if not nospace and ok then
      kill(src);
  end;
end;

end.
