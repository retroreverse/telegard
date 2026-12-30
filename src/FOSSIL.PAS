unit Fossil;

{ Resident unit RES09.  INT 14h FOSSIL driver services, plus the startup
  environment probes (multitasker, SHARE, network redirector), the local
  screen save/restore helpers and the memory reporting helpers.
  Initialization detects the environment and chains ExitProc so the FOSSIL
  port is released at program exit. }

{$A+,B+,F+,G-,I-,R-,S-,V-}

interface

uses Dos, Crt;

type
  FossilInfoRec = record             { INT 14h AH=1Bh driver information }
    Size: Word;
    MajVer, MinVer: Byte;
    IdPtr: PChar;
    InBufSize, InFree, OutBufSize, OutFree: Word;
    ScrWidth, ScrHeight, BaudMask: Byte;
  end;

  ScreenRec = record                 { saved text screen and window }
    Data: array[0..7999] of Byte;
    X1, Y1, X2, Y2, CurX, CurY: Byte;
  end;

const
  FossilActive: Boolean = False;
  VideoSeg: Word = $B800;
  IsMono: Boolean = False;
  ScreenRows: Byte = 25;

var
  FossilExitSave: Pointer;
  FossilPort: Byte;
  FossilInfo: FossilInfoRec;
  ShareInstalled: Boolean;
  NetInstalled: Boolean;
  StatusLineIndex: Integer;
  Multitasker: Word;                 { 0 DOS, 1 DESQview, 2 OS/2, 3 Windows }
  DosMajor, DosMinor: Byte;

procedure GiveTimeSlice;
procedure CheckNetwork;
procedure CheckShare;
procedure DetectMultitasker;
function InitFossil(Port: Byte): Byte;
procedure DeInitFossil;
procedure FossilExitProc;
procedure Com_Flush_Rx;
procedure Com_Flush_Tx;
procedure Com_Purge_Tx;
function Com_Carrier: Boolean;
function Com_Rx: Char;
function Com_Rx_Empty: Boolean;
procedure Com_Tx(C: Char);
procedure Com_Tx_String(S: String);
procedure Com_Lower_DTR;
procedure Com_Raise_DTR;
procedure Com_Set_Speed(Speed: Word);
procedure Com_Set_Flow(SoftFlow, HardFlow: Boolean);
function FossilIdent: String;
procedure SetCursor(On: Boolean);
function GetKey: Char;
procedure GetVideoSeg;
procedure SaveScreen(var Buf: ScreenRec);
procedure SaveClearScreen(var Buf: ScreenRec);
procedure RestoreScreen(var Buf: ScreenRec);
procedure SetScreenLines(Lines: Byte);
procedure SetWindow(X1, Y1, X2, Y2: Byte);
procedure BiosReadChar(X, Y: Integer; var Ch, Attr: Byte);
procedure BiosWriteChar(X, Y: Integer; Ch, Attr: Byte);
function DriveType(Drive: Byte): Byte;
function MemAvailK: Word;
function MaxAvailK: Word;
function StackK: Word;
function DosMemK: Word;
function FreeDosMemK: Word;

implementation

procedure GiveTimeSlice; assembler;
asm
        cmp     Multitasker,0
        jne     @1
        int     28h
        jmp     @9
@1:     cmp     Multitasker,1
        jne     @2
        mov     ax,1000h
        int     15h
        jmp     @9
@2:     cmp     Multitasker,3
        ja      @9
        mov     ax,1680h
        int     2Fh
@9:
end;

procedure CheckNetwork; assembler;
asm
        mov     ax,1100h
        xor     bx,bx
        int     2Fh
        mov     NetInstalled,0
        cmp     al,0FFh
        jne     @1
        mov     NetInstalled,1
@1:
end;

procedure CheckShare; assembler;
asm
        mov     ax,1000h
        int     2Fh
        mov     ShareInstalled,0
        cmp     al,0FFh
        jne     @1
        mov     ShareInstalled,1
@1:
end;

procedure DetectMultitasker;
var
  Unused: Integer;
  Regs: Registers;
begin
  DosMajor := Lo(DosVersion);
  DosMinor := Hi(DosVersion);
  if DosMajor >= 20 then
  begin
    Multitasker := 2;
    DosMajor := DosMajor div 10;
  end
  else
  begin
    Regs.ax := $1600;
    Intr($2F, Regs);
    if (Regs.al >= 3) and (Regs.al < $80) then
    begin
      Multitasker := 3;
      DosMajor := Regs.al;
      DosMinor := Regs.ah;
    end
    else
    begin
      Regs.ax := $2B01;
      Regs.bx := 0;
      Regs.cx := $4445;
      Regs.dx := $5351;
      Intr($21, Regs);
      {$B-}
      if (Regs.al <> $FF) and (Regs.bx >= $200) then
      {$B+}
      begin
        Multitasker := 1;
        DosMajor := Regs.bh;
        DosMinor := Regs.bl;
      end
      else
        Multitasker := 0;
    end;
  end;
end;

function InitFossil(Port: Byte): Byte;
var
  Regs: Registers;
begin
  if FossilActive then
    InitFossil := 3
  else
  begin
    FossilPort := Port - 1;
    if FossilPort < $FF then
    begin
      Regs.dx := FossilPort;
      Regs.ah := 4;
      Intr($14, Regs);
      if Regs.ax = $1954 then
      begin
        FossilActive := True;
        InitFossil := 0;
        Regs.dx := FossilPort;
        Regs.ax := $0FF0;
        Intr($14, Regs);
      end
      else
        InitFossil := 2;
    end
    else
      InitFossil := 1;
  end;
end;

procedure DeInitFossil;
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    FossilActive := False;
    Regs.dx := FossilPort;
    Regs.ah := 5;
    Intr($14, Regs);
  end;
end;

procedure FossilExitProc;
begin
  DeInitFossil;
  ExitProc := FossilExitSave;
end;

procedure Com_Flush_Rx;
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    Regs.ah := $0A;
    Intr($14, Regs);
  end;
end;

procedure Com_Flush_Tx;
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    Regs.ah := 3;
    Intr($14, Regs);
    if Regs.ah and 4 = 4 then
    begin
      Regs.ah := 8;
      Intr($14, Regs);
    end;
  end;
end;

procedure Com_Purge_Tx;
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    Regs.ah := 9;
    Intr($14, Regs);
  end;
end;

function Com_Carrier: Boolean;
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    Regs.ah := 3;
    Intr($14, Regs);
    Com_Carrier := Regs.ax and $80 <> 0;
  end
  else
    Com_Carrier := False;
end;

function Com_Rx: Char;
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    if Com_Rx_Empty then
      Com_Rx := #0
    else
    begin
      Regs.dx := FossilPort;
      Regs.ah := 2;
      Intr($14, Regs);
      Com_Rx := Char(Regs.al);
    end;
  end
  else
    Com_Rx := #0;
end;

function Com_Rx_Empty: Boolean;
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    Regs.ah := $0C;
    Intr($14, Regs);
    Com_Rx_Empty := Regs.ax = $FFFF;
  end
  else
    Com_Rx_Empty := True;
end;

procedure Com_Tx(C: Char);
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    Regs.al := Byte(C);
    Regs.ah := 1;
    Intr($14, Regs);
  end;
end;

procedure Com_Tx_String(S: String);
var
  I: Integer;
begin
  if FossilActive then
    for I := 1 to Length(S) do
      Com_Tx(S[I]);
end;

procedure Com_Lower_DTR;
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    Regs.ax := $0600;
    Intr($14, Regs);
  end;
end;

procedure Com_Raise_DTR;
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    Regs.ax := $0601;
    Intr($14, Regs);
  end;
end;

procedure Com_Set_Speed(Speed: Word);
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    case Speed of
      1200: Regs.al := $83;
      2400: Regs.al := $A3;
      4800: Regs.al := $C3;
      7200, 9600: Regs.al := $E3;
      12000, 14400, 16800, 19200: Regs.al := $03;
      38400: Regs.al := $23;
    else
      Regs.al := $43;
    end;
    Regs.ah := 0;
    Intr($14, Regs);
  end;
end;

procedure Com_Set_Flow(SoftFlow, HardFlow: Boolean);
var
  Regs: Registers;
begin
  if FossilActive then
  begin
    Regs.dx := FossilPort;
    Regs.al := $F0;
    if SoftFlow then Regs.al := Regs.al or 9;
    if HardFlow then Regs.al := Regs.al or 2;
    Regs.ah := $0F;
    Intr($14, Regs);
  end;
end;

function FossilIdent: String;
var
  Regs: Registers;
  P: PChar;
  S: String[75];
  I: Integer;
begin
  S := 'Fossil not initialized';
  if FossilActive then
  begin
    Regs.ah := $1B;
    Regs.dx := FossilPort;
    Regs.es := Seg(FossilInfo);
    Regs.di := Ofs(FossilInfo);
    Regs.cx := SizeOf(FossilInfo);
    Intr($14, Regs);
    P := FossilInfo.IdPtr;
    S := '';
    for I := 1 to 75 do
    begin
      if P^ <> #0 then
        S := S + P^
      else
        Break;
      Inc(P);
    end;
  end;
  FossilIdent := S;
end;

procedure SetCursor(On: Boolean); assembler;
asm
        mov     cx,0708h
        cmp     On,0
        jne     @1
        mov     cx,0F00h
@1:     mov     ah,1
        int     10h
end;

function GetKey: Char;
begin
  while not KeyPressed do
    GiveTimeSlice;
  GetKey := ReadKey;
end;

procedure GetVideoSeg;
begin
  if Mem[0:$449] = 7 then
    VideoSeg := $B000
  else
    VideoSeg := $B800;
  IsMono := VideoSeg = $B000;
end;

procedure SaveScreen(var Buf: ScreenRec);
var
  X, Y, I: Integer;
begin
  GetVideoSeg;
  Buf.X1 := 1;
  Buf.Y1 := 1;
  Buf.X2 := 80;
  Buf.Y2 := ScreenRows;
  Buf.CurX := WhereX;
  Buf.CurY := WhereY;
  I := 0;
  for Y := 1 to ScreenRows do
    for X := 1 to 80 do
    begin
      if not DirectVideo then
        BiosReadChar(X, Y, Buf.Data[I], Buf.Data[I + 1])
      else
      begin
        inline($FA);
        Buf.Data[I] := Mem[VideoSeg:(Y - 1) * 160 + (X - 1) * 2];
        Buf.Data[I + 1] := Mem[VideoSeg:(Y - 1) * 160 + (X - 1) * 2 + 1];
        inline($FB);
      end;
      Inc(I, 2);
    end;
end;

procedure SaveClearScreen(var Buf: ScreenRec);
begin
  SaveScreen(Buf);
  SetWindow(1, 1, 80, ScreenRows);
  TextAttr := 7;
  ClrScr;
end;

procedure RestoreScreen(var Buf: ScreenRec);
var
  X1, Y1, X2, Y2, X, Y, I: Integer;
begin
  GetVideoSeg;
  SetWindow(1, 1, 80, ScreenRows);
  TextAttr := 7;
  X1 := Buf.X1;
  Y1 := Buf.Y1;
  X2 := Buf.X2;
  Y2 := Buf.Y2;
  GotoXY(Buf.CurX, Buf.CurY);
  I := 0;
  for Y := Y1 to Y2 do
    for X := X1 to X2 do
    begin
      if not DirectVideo then
        BiosWriteChar(X, Y, Buf.Data[I], Buf.Data[I + 1])
      else
      begin
        inline($FA);
        Mem[VideoSeg:(Y - 1) * 160 + (X - 1) * 2] := Buf.Data[I];
        Mem[VideoSeg:(Y - 1) * 160 + (X - 1) * 2 + 1] := Buf.Data[I + 1];
        inline($FB);
      end;
      Inc(I, 2);
    end;
end;

procedure SetScreenLines(Lines: Byte); assembler;
asm
        cmp     Lines,0
        je      @2
        mov     ax,1202h
        mov     bl,30h
        int     10h
        mov     ax,0003h
        int     10h
        mov     bl,0
        cmp     Lines,2
        jne     @a
        mov     ax,1111h
        jmp     @1
@a:     cmp     Lines,3
        jne     @b
        mov     ax,1112h
        jmp     @1
@b:     mov     ax,1114h
@1:     int     10h
@2:     mov     ax,1130h
        xor     dx,dx
        xor     bh,bh
        int     10h
        or      dx,dx
        jne     @3
        mov     dx,24
@3:     inc     dx
        mov     ScreenRows,dl
end;

procedure SetWindow(X1, Y1, X2, Y2: Byte);
begin
  if (X1 >= 1) and (X2 <= 80) and (Y1 >= 1) and (Y2 <= ScreenRows) then
  begin
    WindMin := (Y1 - 1) * 256 + (X1 - 1);
    WindMax := (Y2 - 1) * 256 + (X2 - 1);
    GotoXY(1, 1);
  end;
end;

procedure BiosReadChar(X, Y: Integer; var Ch, Attr: Byte);
var
  OldX, OldY: Integer;
  Regs: Registers;
begin
  Regs.bh := 0;
  Regs.ah := 3;
  Intr($10, Regs);
  OldX := Regs.dl + 1;
  OldY := Regs.dh + 1;
  Regs.dh := Y - 1;
  Regs.dl := X - 1;
  Regs.bh := 0;
  Regs.ah := 2;
  Intr($10, Regs);
  Regs.bh := 0;
  Regs.ah := 8;
  Intr($10, Regs);
  Ch := Regs.al;
  Attr := Regs.ah;
  Regs.dh := OldY - 1;
  Regs.dl := OldX - 1;
  Regs.bh := 0;
  Regs.ah := 2;
  Intr($10, Regs);
end;

procedure BiosWriteChar(X, Y: Integer; Ch, Attr: Byte);
var
  OldX, OldY: Integer;
  Regs: Registers;
begin
  Regs.bh := 0;
  Regs.ah := 3;
  Intr($10, Regs);
  OldX := Regs.dl + 1;
  OldY := Regs.dh + 1;
  Regs.dh := Y - 1;
  Regs.dl := X - 1;
  Regs.bh := 0;
  Regs.ah := 2;
  Intr($10, Regs);
  Regs.al := Ch;
  Regs.bl := Attr;
  Regs.cx := 1;
  Regs.bh := 0;
  Regs.ah := 9;
  Intr($10, Regs);
  Regs.dh := OldY - 1;
  Regs.dl := OldY - 1;
  Regs.bh := 0;
  Regs.ah := 2;
  Intr($10, Regs);
end;

function DriveType(Drive: Byte): Byte;
var
  Regs: Registers;
  T: Byte;
begin
  T := 0;
  FillChar(Regs, SizeOf(Regs), 0);
  if NetInstalled then
  begin
    Regs.cx := Drive;
    Regs.ax := $150B;
    Intr($2F, Regs);
    if Regs.flags and 1 = 0 then
      if (Regs.ax <> 0) and (Regs.bx = $ADAD) then
        T := 3;
  end;
  if T = 0 then
  begin
    Regs.bl := Drive + 1;
    Regs.ax := $4409;
    Intr($21, Regs);
    if Regs.flags and 1 = 0 then
      if Odd(Regs.dx shr 12) then
        T := 4
      else
      begin
        Regs.bl := Drive + 1;
        Regs.ax := $4408;
        Intr($21, Regs);
        if Regs.flags and 1 = 0 then
          if Regs.ax = 0 then
            T := 1
          else
            T := 2;
      end;
  end;
  DriveType := T;
end;

function MemAvailK: Word;
begin
  MemAvailK := MemAvail div 1024;
end;

function MaxAvailK: Word;
begin
  MaxAvailK := MaxAvail div 1024;
end;

function StackK: Word; assembler;
asm
        mov     ax,sp
        xor     dx,dx
        mov     bx,1024
        div     bx
        cmp     dx,32
        jle     @1
        add     ax,1
@1:
end;

function DosMemK: Word; assembler;
asm
        mov     ah,62h
        int     21h
        mov     es,bx
        mov     ax,es:[2]
        sub     ax,bx
        xor     dx,dx
        mov     bx,64
        div     bx
        cmp     dx,32
        jle     @1
        add     ax,1
@1:
end;

function FreeDosMemK: Word; assembler;
asm
        mov     ah,48h
        mov     bx,0FFFFh
        int     21h
        jc      @1
        mov     es,ax
        mov     ah,49h
        int     21h
        mov     bx,0
@1:     xor     dx,dx
        mov     ax,bx
        mov     bx,64
        div     bx
        cmp     dx,32
        jle     @2
        add     ax,1
@2:
end;

begin
  DetectMultitasker;
  CheckShare;
  CheckNetwork;
  FossilExitSave := ExitProc;
  ExitProc := @FossilExitProc;
end.
