unit Nodelist;

{ Version 6 NODELIST.IDX and NODELIST.DAT lookup. }

{$A+,B+,F+,G-,I-,O+,R-,S-,V-}

interface

type
  TNodeQuery = String[120];

function nlexists: Boolean;
function nlopen: Boolean;
procedure nlclose;
function nlfind(Zone, Net, Node: Word): Boolean;
procedure nlpart(var S: String; var Part: LongInt; Delimiter: Char);
procedure parsenode(S: String; var Zone, Net, Node: LongInt);
function nodeexists(Zone, Net, Node: Word): Boolean;
procedure nlsearch(Query: TNodeQuery);

implementation

uses
  Dos, Common, Common3, MsgCtrl, BBSUTIL;

var
  NodelistIndex: File;  { Binary file handle }
  NodelistData: File;  { Binary file handle }

{ Return Present. }
function nlexists: Boolean;
var
  Present: Boolean;  { Present flag for nlexists }
begin
  Present := False;
  if NetworkSettings.nodepath <> '' then
    if exist(NetworkSettings.nodepath + 'NODELIST.IDX') then
      if exist(NetworkSettings.nodepath + 'NODELIST.DAT') then Present := True;
  nlexists := Present;
end;

{ Return Opened after calling OpenFile. }
function nlopen: Boolean;
var
  Opened: Boolean;  { Opened flag for nlopen }
begin
  Opened := nlexists;
  if Opened then
  begin
    Assign(NodelistIndex, NetworkSettings.nodepath + 'NODELIST.IDX');
    Assign(NodelistData, NetworkSettings.nodepath + 'NODELIST.DAT');
    OpenFile(NodelistIndex, 64, SizeOf(NodeIndexRec));
    Opened := IOResult = 0;
    if Opened then
    begin
      OpenFile(NodelistData, 64, SizeOf(TGNodeDataRec));
      Opened := IOResult = 0;
      if not Opened then Close(NodelistIndex);
    end;
  end;
  nlopen := Opened;
end;

{ Handle nlclose using FileRec and NodelistIndex. }
procedure nlclose;
begin
  if FileRec(NodelistIndex).Mode <> fmClosed then Close(NodelistIndex);
  if FileRec(NodelistData).Mode <> fmClosed then Close(NodelistData);
end;

{ Update NodelistZone and CurNet during nlfind. }
function nlfind(Zone, Net, Node: Word): Boolean;
var
  FoundAt, I, NumRead, CurNet, CurNode: Integer;  { Found at, i, number read, current net and current node for nlfind }
  Index: array[1..512] of NodeIndexRec;  { Data read from NodelistIndex }
begin
  NodelistZone := 0;
  CurNet := 0;
  CurNode := 0;
  if nlopen then
  begin
    Seek(NodelistIndex, 1);
    FoundAt := -1;
    while (not Eof(NodelistIndex)) and (FoundAt = -1) do
    begin
      BlockRead(NodelistIndex, Index, 512, NumRead);
      for I := 1 to NumRead do
      begin
        if FoundAt >= 0 then Break;
        NodelistEntry := Index[I];
        CurNet := NodelistEntry.Net;
        CurNode := NodelistEntry.Node;
        case NodelistEntry.Node of
          -2:
            begin
              NodelistZone := NodelistEntry.Net;
              CurNet := 0;
              CurNode := 0;
            end;
          -1:
            begin
              CurNet := NodelistEntry.Net;
              CurNode := 0;
            end;
        end;
        if Zone = NodelistZone then
          if LongInt(Net) = CurNet then
            if LongInt(Node) = CurNode then
              FoundAt := FilePos(NodelistIndex) - NumRead + I - 1;
      end;
    end;
    if FoundAt >= 0 then
    begin
      Seek(NodelistData, FoundAt);
      BlockRead(NodelistData, NodelistRecord, 1);
    end;
    nlclose;
  end
  else FoundAt := -2;
  if FoundAt < 0 then
  begin
    FillChar(NodelistRecord, SizeOf(NodelistRecord), 0);
    NodelistZone := Zone;
    NodelistEntry.Net := Net;
    NodelistEntry.Node := Node;
    NodelistRecord.Net := Net;
    NodelistRecord.Node := Node;
  end;
  nlfind := FoundAt <> -1;
end;

{ Update Part during nlpart. }
procedure nlpart(var S: String; var Part: LongInt; Delimiter: Char);
begin
  if Delimiter = '@' then S := S + '@';
  Part := -1;
  if Pos(Delimiter, S) > 0 then
  begin
    if S[1] <> '?' then Part := value(Copy(S, 1, Pos(Delimiter, S) - 1));
    Delete(S, 1, Pos(Delimiter, S));
  end;
end;

{ Call nlpart from parsenode. }
procedure parsenode(S: String; var Zone, Net, Node: LongInt);
begin
  if Pos('.', S) > 0 then Delete(S, Pos('.', S), Length(S));
  nlpart(S, Zone, ':');
  nlpart(S, Net, '/');
  nlpart(S, Node, '@');
end;

{ Update Again and SavedPause during nlsearch. }
procedure nlsearch(Query: TNodeQuery);
var
  Again, ProgressShown, NameSearch, Finished: Boolean;  { Again, progress shown, name search and finished flag for nlsearch }
  NumRead, Percentage, Matches: Integer;  { Number read, percentage and matches for nlsearch }
  Index: array[1..512] of NodeIndexRec;  { Data read from NodelistIndex }
  Records: array[1..16] of TGNodeDataRec;  { Data read from NodelistData }
  J, I, Scanned, Total, Zone, Net, Node: LongInt;  { J through node for nlsearch }
  SavedPause: Byte;  { Saved pause for nlsearch }

  { Show record and update ProgressShown. }
  procedure ShowRecord;
  begin
    if ProgressShown then sprompt(^M);
    setparam(2, addrstr(NodelistZone, NodelistRecord.Net, NodelistRecord.Node, 0));
    setparam(3, highlight(asciiz2str(NodelistRecord.Name, 34), Query));
    setparam(4, highlight(asciiz2str(NodelistRecord.City, 30), Query));
    setparam(5, zeropad(NodelistRecord.Rate * 3, 2));
    setparam(6, cstrl(NodelistRecord.Cost));
    setparam(7, highlight(asciiz2str(NodelistRecord.Phone, 40), Query));
    lprintacr(LangStr(1512));
    ProgressShown := False;
    Inc(Matches);
  end;

  { Show progress and update Percentage. }
  procedure ShowProgress;
  begin
    Percentage := Round(Scanned / Total * 100.0);
    if Percentage mod 5 <> 0 then Exit;
    if ProgressShown then
      sprompt(#8#8#8#8 + mln(cstrl(Percentage) + '%', 4))
    else
    begin
      ProgressShown := True;
      lprompt(LangStr(1507) + (mln(cstrl(Percentage) + '%', 4)));
    end;
  end;

begin
  if Query = '' then lprintn(1500);
  Again := nlopen;
  SavedPause := pausemode;
  if Again then
  begin
    while Again and (not HangUp) do
    begin
      Percentage := 0;
      ProgressShown := False;
      abort := False;
      if Query = '' then
      begin
        Query := '';
        lprintn(1501);
        lprintn(1502);
        lprintn(1503);
        lprintn(1504);
        NodeListInputHelp := LangStr(1506);
        input(LangStr(1505), Query, 75, 1, 0);
      end
      else Again := False;
      if Query = '' then Exit;
      Query := allcaps(Query);
      NameSearch := False;
      for J := 1 to Length(Query) do
        if not (Query[J] in ['.'..':','?']) then NameSearch := True;
      Matches := 0;
      pausemode := 3;
      clearparams;
      setparam(1, Query);
      if NameSearch then lprintn(1509)
      else lprintn(1508);
      lprintn(1510);
      lprintn(1511);
      if not NameSearch then
      begin
        parsenode(Query, Zone, Net, Node);
        Query := '';
      end;
      Finished := False;
      Seek(NodelistIndex, 1);
      Seek(NodelistData, 1);
      if NameSearch then Total := FileSize(NodelistData)
      else Total := FileSize(NodelistIndex);
      Scanned := 0;
      NodelistZone := 0;
      while (not Finished) and (not HangUp) do
      begin
        if NameSearch then
        begin
          BlockRead(NodelistData, Records, 16, NumRead);
          for I := 1 to NumRead do
          begin
            if abort then Break;
            NodelistRecord := Records[I];
            if Common.zone in NodelistRecord.Flags then NodelistZone := NodelistRecord.Net;
            if Pos(Query, allcaps('*' +
              NodelistRecord.Name + NodelistRecord.City + NodelistRecord.Phone)) > 0 then ShowRecord;
            Inc(Scanned);
            ShowProgress;
            wkey;
          end;
          Finished := NumRead <> 16;
        end
        else
        begin
          BlockRead(NodelistIndex, Index, 256, NumRead);
          for I := 1 to NumRead do
          begin
            if abort then Break;
            NodelistEntry := Index[I];
            case NodelistEntry.Node of
              -2:
                begin
                  NodelistZone := NodelistEntry.Net;
                  NodelistEntry.Net := 0;
                  NodelistEntry.Node := 0;
                end;
              -1: NodelistEntry.Node := 0;
            end;
            if (Zone = -1) or (NodelistZone = Zone) then
              if (Net = -1) or (NodelistEntry.Net = Net) then
                if (Node = -1) or (NodelistEntry.Node = Node) then
                begin
                  J := FilePos(NodelistIndex) - NumRead + I - 1;
                  Seek(NodelistData, J);
                  BlockRead(NodelistData, NodelistRecord, 1);
                  ShowRecord;
                end;
            wkey;
          end;
          Inc(Scanned, NumRead);
          ShowProgress;
          Finished := NumRead <> 256;
        end;
        if abort or HangUp then Break;
      end;
      pausemode := SavedPause;
      if ProgressShown and (not abort) then
        for J := 1 to lennmci(LangStr(1507)) + 4 do sprompt(#8' '#8);
      clearparams;
      setparam(1, cstrl(Matches));
      if Matches = 0 then lprintn(1513)
      else lprintn(1514);
      if Again then Again := pynq(LangStr(1515), False);
      if Again then Query := '';
    end;
    nlclose;
  end
  else lprintn(1196);
  pausemode := SavedPause;
end;

{ Return the result of nlfind. }
function nodeexists(Zone, Net, Node: Word): Boolean;
begin
  nodeexists := nlfind(Zone, Net, Node);
end;

end.
