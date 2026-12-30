with Guikit.Utf8;
with Ada.Numerics.Elementary_Functions;
package body Guikit.Browser_Controls is
   procedure Star (Triangles : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
                   X, Y : Float; Filled : Boolean) is
      use Guikit.Draw;
      type Point is record
         DX, DY : Float;
      end record;
      Rim : constant array (0 .. 9) of Point :=
        [(0.0, -1.0), (0.2245, -0.3090), (0.9511, -0.3090), (0.3633, 0.1180), (0.5878, 0.8090),
         (0.0, 0.3820), (-0.5878, 0.8090), (-0.3633, 0.1180), (-0.9511, -0.3090), (-0.2245, -0.3090)];
      Radius : constant Float := 0.82 * 20.0 / 1.9;
   begin
      for I in Rim'Range loop
         declare
            A : constant Point := Rim (I);
            B : constant Point := Rim ((I + 1) mod 10);
            AX : constant Float := X + Radius * A.DX;
            AY : constant Float := Y + Radius * A.DY;
            BX : constant Float := X + Radius * B.DX;
            BY : constant Float := Y + Radius * B.DY;
            Len : constant Float := Ada.Numerics.Elementary_Functions.Sqrt ((BX - AX) ** 2 + (BY - AY) ** 2);
            U : constant Float := (AY - BY) / Len;
            V : constant Float := (BX - AX) / Len;
         begin
            if Filled then
               Triangles.Append (Triangle_Command'(X, Y, AX, AY, BX, BY, Accent_Gold_Color));
            else
               Triangles.Append (Triangle_Command'(AX + U, AY + V, AX - U, AY - V, BX + U, BY + V, Muted_Text_Color));
               Triangles.Append (Triangle_Command'(BX + U, BY + V, AX - U, AY - V, BX - U, BY - V, Muted_Text_Color));
            end if;
         end;
      end loop;
   end Star;
   function Filter_Width (Width : Positive; Editing : Boolean) return Natural is
     (if Width >= 670 then 154 elsif Editing then 122
      elsif Width >= 440 then Integer'Min (112, Width - 385) else 0);
   function Fraction (X, Left : Integer; Width : Positive) return Long_Float is
     (Long_Float'Max (0.0, Long_Float'Min (1.0, (Long_Float (X) - Long_Float (Left)) /
        Long_Float (Integer'Max (1, Width - 1)))));
   function Step (Value : String; Offset : Natural; Forward : Boolean) return Natural is
      P : Natural := Natural'Min (Value'Length, Offset);
   begin
      loop
         exit when (if Forward then P = Value'Length else P = 0);
         P := P + (if Forward then 1 else -1);
         exit when P = Value'Length or else Character'Pos (Value (Value'First + P)) not in 128 .. 191;
      end loop;
      return P;
   end Step;
   function Viewport (Value : String; Offset, Units : Natural) return String is
      Stop : constant Natural := Natural'Min (Value'Length, Offset);
      Start : Natural := Stop;
      Prev : Natural;
      Room : Natural := Integer'Max (0, Units - 1);
   begin
      while Start > 0 loop
         Prev := Step (Value, Start, False);
         declare
            Size : constant Natural := Utf8.Display_Units (Value (Value'First + Prev .. Value'First + Start - 1));
         begin
            exit when Size > Room;
            Room := Room - Size;
            Start := Prev;
         end;
      end loop;
      return Value (Value'First + Start .. Value'First + Stop - 1) & "|" &
        Utf8.Prefix_By_Units (Value (Value'First + Stop .. Value'Last), Room);
   end Viewport;
end Guikit.Browser_Controls;
