unit NodeEdit;

{ NODES.DAT editor. }
{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

uses Common;

const
  nodechanged: Boolean = False;

function nstatus(N: NodesRec): String;
procedure nei(Before, Count: Integer);
procedure nepi(Source, Before: Integer);
procedure ned(Index: Integer);
procedure nep(Source, Before: Integer);
procedure nem(Index: Word);
procedure nodeeditor;

implementation

uses
  SYSOP10, Common3, Sysop21, SysopCfg;

{ Evaluate nstatus using StatusID. }
function nstatus(N: NodesRec): String;
begin
  case N.StatusID of
    0: nstatus := 'Waiting';
    1: nstatus := 'Available';
    2: nstatus := 'Event';
    3: nstatus := 'Online';
    4: nstatus := 'Resetting';
  end;
end;

{ Update NodeData.LogonACS and NodeData.LogonBPS during nei. }
procedure nei(Before, Count: Integer);
var
  I: Integer;
begin
  syslog('* Inserted new node');
  OpenFile(NodeFile, 18, SizeOf(NodesRec));
  for I := FileSize(NodeFile) - 1 downto Before do
  begin
    Seek(NodeFile, I);
    Read(NodeFile, NodeData);
    Seek(NodeFile, (I + 1) + (Count - 1));
    Write(NodeFile, NodeData);
  end;
  FillChar(NodeData, SizeOf(NodesRec), 0);
  NodeData.LogonACS := '^';
  NodeData.LogonBPS := Config.MinBaud;
  NodeData.NodePhone := Config.BBSPhone;
  for I := 1 to Count do
  begin
    Seek(NodeFile, I - 1 + Before);
    Write(NodeFile, NodeData);
  end;
  Close(NodeFile);
  nodechanged := True;
end;

{ Update nodechanged during nepi. }
procedure nepi(Source, Before: Integer);
var
  I: Integer;
begin
  syslog('* Inserted new node (copied)');
  OpenFile(NodeFile, 18, SizeOf(NodesRec));
  for I := FileSize(NodeFile) - 1 downto Before do
  begin
    Seek(NodeFile, I);
    Read(NodeFile, NodeData);
    Seek(NodeFile, I + 1);
    Write(NodeFile, NodeData);
  end;
  Seek(NodeFile, Source);
  Read(NodeFile, NodeData);
  Seek(NodeFile, Before);
  Write(NodeFile, NodeData);
  Close(NodeFile);
  nodechanged := True;
end;

{ Update nodechanged during ned. }
procedure ned(Index: Integer);
var
  I: Integer;
  Other: NodesRec;  { Data read from NodeFile }
begin
  loadboard(Index);
  nl;
  sprint('`07Selected node: `0ENode ' + cstrl(Index + 1));
  if pynq('`0CDelete this? [~&Y]: `0B', False) then
  begin
    syslog('* Deleted node #`0E' + cstrl(Index + 1));
    OpenFile(NodeFile, 18, SizeOf(NodesRec));
    for I := Index to FileSize(NodeFile) - 2 do
    begin
      Seek(NodeFile, I + 1);
      Read(NodeFile, Other);
      Seek(NodeFile, I);
      Write(NodeFile, Other);
    end;
    Seek(NodeFile, FileSize(NodeFile) - 1);
    Truncate(NodeFile);
    Close(NodeFile);
    nodechanged := True;
  end;
end;

{ Update Step and nodechanged during nep. }
procedure nep(Source, Before: Integer);
var
  I, Step, Count: Integer;  { I, step and count for nep }
  Other: NodesRec;  { Data read from NodeFile }
begin
  OpenFile(NodeFile, 18, SizeOf(NodesRec));
  Seek(NodeFile, Source);
  Read(NodeFile, Other);
  Count := FileSize(NodeFile);
  if Before > Source then Dec(Before);
  I := Source;
  if Source > Before then Step := -1
  else Step := 1;
  while I <> Before do
  begin
    if I + Step < Count then
    begin
      Seek(NodeFile, I + Step);
      Read(NodeFile, NodeData);
      Seek(NodeFile, I);
      Write(NodeFile, NodeData);
    end;
    Inc(I, Step);
  end;
  Seek(NodeFile, Before);
  Write(NodeFile, Other);
  Close(NodeFile);
  nodechanged := True;
end;

{ Update Key and NodeData.Active during nem. }
procedure nem(Index: Word);
var
  Key: Char;  { Key for nem }
begin
  Key := ' ';
  OpenFile(NodeFile, 64, SizeOf(NodesRec));
  Seek(NodeFile, Index);
  Read(NodeFile, NodeData);
  Close(NodeFile);
  repeat
    if Key <> '?' then
    begin
      sysophead('Node Manager - Editing #' + cstrl(Index + 1));
      printopt('A. Active        ', syn(NodeData.Active));
      printopt('B. Login start   ', zeropad(NodeData.LogonBegin div 60, 2) +
         ':' + zeropad(NodeData.LogonBegin mod 60, 2));
      printopt('C. Login end     ', zeropad(NodeData.LogonEnd div 60, 2) +
         ':' + zeropad(NodeData.LogonEnd mod 60, 2));
      printopt('D. Login ACS     ', qstr(NodeData.LogonACS));
      printopt('E. Login bps     ', cstrl(NodeData.LogonBPS) + ' bps');
      printopt('F. Node phone    ', NodeData.NodePhone);
      nl;
      printopt('M. Modem config', '');
    end;
    getselection(Key, #13'ABCDEFMQ');
    case Key of
      'A': NodeData.Active := not NodeData.Active;
      'B', 'C':
        if pynq('`0CSpecify node activity period? [~&Y]: `0B', False) then
        begin
          if Key = 'B' then inputtime('`07Enter login starting:', NodeData.LogonBegin)
          else inputtime('`07Enter login ending:', NodeData.LogonEnd);
        end
        else
        begin
          NodeData.LogonBegin := 0;
          NodeData.LogonEnd := 0;
        end;
      'D': inputdefault('`07Enter login ACS:~SM`09:`1F', NodeData.LogonACS);
      'E': pickvalue('`07Enter minimum login bps', NodeData.LogonBPS);
      'F':
        if pynq('`0CDoes this node use the primary phone number? [~&Y]: `0B', False) then
          NodeData.NodePhone := Config.BBSPhone
        else inputphone('`07Enter node ' + cstrl(Index + 1) + ' phone number: `1F',
          NodeData.NodePhone, 2);
      'M': pomodem(Boolean(Index + 1));
    end;
  until (Key = 'Q') or HangUp;
  OpenFile(NodeFile, 65, SizeOf(NodesRec));
  Seek(NodeFile, Index);
  Write(NodeFile, NodeData);
  Close(NodeFile);
end;

{ Update nodechanged and Key during nodeeditor. }
procedure nodeeditor;
var
  Key: Char;  { Key for nodeeditor }
  Count, Destination, Index: Word;  { Count, destination and index for nodeeditor }
  Reserved: String; { Original frame slot. }
begin
  nodechanged := False;
  Key := #0;
  repeat
    if Key <> '?' then
    begin
      sysophead('Node Manager');
      sprint('`09Num   Act Start End   Login ACS                                BPS    Status');
      sprint('----- --- ----- ----- ---------------------------------------- ------ --------');
      Index := 0;
      abort := False;
      OpenFile(NodeFile, 64, SizeOf(NodesRec));
      Count := FileSize(NodeFile);
      Close(NodeFile);
      while (Index < Count) and (not abort) and (not HangUp) do
      begin
        OpenFile(NodeFile, 64, SizeOf(NodesRec));
        Seek(NodeFile, Index);
        Read(NodeFile, NodeData);
        Close(NodeFile);
        print('`0B' + mln(cstrl(Index + 1), 5) + ' `0C' +
          mln(syn(NodeData.Active), 4) + '`0A' +
          zeropad(NodeData.LogonBegin div 60, 2) + ':' +
          zeropad(NodeData.LogonBegin mod 60, 2) + ' ' +
          zeropad(NodeData.LogonEnd div 60, 2) + ':' +
          zeropad(NodeData.LogonEnd mod 60, 2) + ' `0E' +
          mln(NodeData.LogonACS, 40) + ' `0B' +
          mln(cstrl(NodeData.LogonBPS), 7) + '`0E' + nstatus(NodeData));
        Inc(Index);
      end;
    end;
    nl;
    lprompt('`09Node manager (?=Help) : `0B');
    onek(Key, 'QCDIMPS?'#13);
    nl;
    case Key of
      '?':
        begin
          keyprompt(17, 11, #13'Redisplay', 'Quit');
          keyprompt(17, 11, 'Copy node', 'Modify node');
          keyprompt(17, 11, 'Delete node', 'Position node');
          keyprompt(17, 11, 'Insert node', '');
        end;
      'C':
        if inwq('Copy which node (~&1-~&2): `1F', Index, 1, Count) then
          if inwq('`09Insert before which node (~&1-~&2): `1F', Destination, 1, Count + 1) then
            nepi(Index - 1, Destination - 1);
      'D':
        if Count > 0 then
          if inwq('`09Delete which node (~&1-~&2): `1F', Index, 1, Count) then
            ned(Index - 1);
      'I':
        if inwq('`09Insert before which node (~&1-~&2): `1F', Index, 1, Count + 1) then
          if inwq('`09Insert how many nodes (~&1-~&2): `1F', Destination, 1, 999) then
            nei(Index - 1, Destination)
          else nei(Index - 1, 1);
      'M':
        if inwq('`09Modify which node (~&1-~&2): `1F', Index, 1, Count) then
          nem(Index - 1);
      'P':
        if inwq('`09Move which node (~&1-~&2): `1F', Index, 2, Count) then
          if inwq('`09Move before which node (~&1-~&2): `1F', Destination, 2, Count) then
            if (Destination <> Index) and (Index + 1 <> Destination) then
              nep(Index - 1, Destination - 1);
    end;
  until (Key = 'Q') or HangUp;
end;

end.
