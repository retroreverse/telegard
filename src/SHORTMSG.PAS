unit ShortMsg;

{ Overlay 14: multinode "who's online" list and node-to-node messages.
  Reads NODES.DAT (NodesRec, $13D bytes) and hands messages to LOGON2. }

{$A+,B+,F+,G-,I+,O+,R-,S-,V-}

interface

uses Common, Common3;

function NodeOnline(Node: Integer): Boolean;
procedure ListNodes;
procedure WhosOnline;
procedure SendNodeMsg(NodeStr, Msg: String);

implementation
uses MISCX, LOGON2;


function NodeOnline(Node: Integer): Boolean;
var
  n: NodesRec;
begin
  OpenFile(NodeFile, $40, SizeOf(NodesRec));
  if Node <= FileSize(NodeFile) then
  begin
    Seek(NodeFile, Node - 1);
    Read(NodeFile, n);
    NodeOnline := n.statusid = 3;
  end
  else
    NodeOnline := False;
  Close(NodeFile);
end;

procedure ListNodes;
var
  n: NodesRec;
  i: Integer;
begin
  OpenFile(NodeFile, $40, SizeOf(NodesRec));
  lprintn($77C);
  lprintn($77D);
  i := 0;
  while not Eof(NodeFile) do
  begin
    Read(NodeFile, n);
    Inc(i);
    if n.active then
    begin
      clearparams;
      setparam(1, cstrl(i));
      setparam(3, n.realname);
      setparam(2, n.handle);
      setparam(4, n.location);
      setparam(5, ctime(n.logontime));
      setparam(6, n.status);
      if n.bpsrate = 0 then
        setparam(7, LangStr(8))
      else
        setparam(7, cstrl(n.bpsrate));
      case n.statusid of
        0: lprintn($77F);
        1: lprintn($781);
        2: lprintn($780);
        3: lprintn($77E);
      else
        lprintn($782);
      end;
    end;
  end;
  Close(NodeFile);
  nl;
end;

procedure WhosOnline;
begin
  lprintn($77B);
  ListNodes;
end;

procedure SendNodeMsg(NodeStr, Msg: String);
var
  ok: Boolean;
begin
  if Config.multinode then
  begin
    if (NodeStr = '') or (Msg = '') then
    begin
      lprintn($794);
      if NodeStr = '' then
      begin
        ListNodes;
        inputmain(LangStr($795), NodeStr, ['0'..'9'], 0, 3, 1, 0);
        if value(NodeStr) > 0 then
          if not NodeOnline(value(NodeStr)) then
          begin
            lprintn($798);
            NodeStr := '';
          end;
      end;
      if (NodeStr <> '') and (Msg = '') then
        input(LangStr($796), Msg, $46, 0, 6);
      if (NodeStr <> '') and (Msg <> '') then
        if cso then
          ok := pynq(LangStr($797), True)
        else
          ok := True;
    end
    else
      ok := False;
    if ok then
      Msg := LangStr($79E) + Msg + LangStr($79F);
    if (NodeStr <> '') and (Msg <> '') then
      ssmnode(value(NodeStr), 0, 0, Msg);
  end;
end;

end.
