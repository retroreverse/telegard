unit BaseCode;

{$A+,B+,F+,G-,I-,R-,S-,V-}

interface

function RadixStr(Value: LongInt; Radix: Word; Width: Byte): String;
function DecodeName(Encoded: String): String;

{ Initialized alphabet at DS:$0CDC. It is public so the two-pass matcher
  resolves its moving address through re/dseg.toml (RadixDigits). }
const
  RadixDigits: array[0..45] of Char =
    '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ!@#$%^&*()';

implementation
uses JAM;


function RadixStr(Value: LongInt; Radix: Word; Width: Byte): String;
var
  Digits: String;
begin
  Digits := '';
  repeat
    Digits := RadixDigits[Value mod Radix] + Digits;
    Value := Value div Radix
  until Value = 0;
  while Length(Digits) < Width do
    Digits := '0' + Digits;
  RadixStr := Digits
end;

function DecodeName(Encoded: String): String;
var
  Decoded: String;
  Key, LengthKey, Count: Byte;
  Index: Integer;
begin
  Decoded := '';
  Count := Length(Encoded);
  LengthKey := 19 * Pred(Pos(Encoded[1], RadixDigits)) +
               Pred(Pos(Encoded[2], RadixDigits));
  Key := 17 * Pred(Pos(Char(Byte(Encoded[Count - 2]) xor LengthKey), RadixDigits)) +
         Pred(Pos(Char(Byte(Encoded[Count - 1]) xor LengthKey), RadixDigits));
  Count := Byte(Encoded[Count]) xor Key;
  for Index := 3 to Count + 2 do
    Decoded := Decoded + Char(Byte(Encoded[Index]) xor Key);
  DecodeName := Decoded
end;

end.
