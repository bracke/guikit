with Ada.Numerics.Elementary_Functions;
with Ada.Unchecked_Deallocation;
with System.Storage_Elements;

package body Guikit.Vulkan.Software is

   use type System.Address;

   type Linear_Pixel is record
      R, G, B : Float := 0.0;
   end record;
   type Linear_Frame is array (Natural range <>) of Linear_Pixel;
   type Frame_Access is access Linear_Frame;
   procedure Free is new Ada.Unchecked_Deallocation (Linear_Frame, Frame_Access);

   function Pow (Base, Exponent : Float) return Float is
     (if Base <= 0.0 then 0.0
      else Ada.Numerics.Elementary_Functions.Exp (Exponent * Ada.Numerics.Elementary_Functions.Log (Base)));

   function To_Linear (S : Float) return Float is
     (if S <= 0.04045 then S / 12.92 else Pow ((S + 0.055) / 1.055, 2.4));

   function To_Encoded (L : Float) return Interfaces.Unsigned_8 is
      C : constant Float := Float'Min (1.0, Float'Max (0.0, L));
      S : constant Float := (if C <= 0.003_130_8 then C * 12.92 else 1.055 * Pow (C, 1.0 / 2.4) - 0.055);
   begin
      return Interfaces.Unsigned_8 (Float'Rounding (Float'Min (1.0, Float'Max (0.0, S)) * 255.0));
   end To_Encoded;

   --  Each sRGB byte's value in linear light, as an sRGB texture is read.
   Decoded : constant array (Interfaces.Unsigned_8) of Float :=
     [for B in Interfaces.Unsigned_8 => To_Linear (Float (B) / 255.0)];

   procedure Paint
     (Batch  : Submission_Batch;
      Width  : Positive;
      Height : Positive;
      Pixels : out Pixel_Buffer)
   is
      Frame : Frame_Access := new Linear_Frame (0 .. Width * Height - 1);

      --  Each role's colour, in linear light, and its opacity.
      type Resolved is record
         R, G, B, A : Float := 0.0;
      end record;
      Colors : array (Guikit.Draw.Render_Color) of Resolved;

      --  The text atlas, a coverage byte a pixel.
      Atlas_Bytes : constant Natural :=
        (if Batch.Atlas_Pixels = System.Null_Address or else Batch.Atlas_Width = 0 or else Batch.Atlas_Height = 0
         then 0 else Natural'Min (Batch.Atlas_Bytes, Batch.Atlas_Width * Batch.Atlas_Height));

      type Point is record
         X, Y : Float;
      end record;

      --  Where P lies against the edge from A to B: positive on the side a
      --  triangle wound as Paint winds it has its inside.
      function Edge (A, B, P : Point) return Float is
        ((P.X - A.X) * (B.Y - A.Y) - (P.Y - A.Y) * (B.X - A.X));

      --  A left edge, or a top one: a pixel centre on it is inside.
      function Top_Left (A, B : Point) return Boolean is
        (B.Y - A.Y > 0.0 or else (B.Y = A.Y and then B.X - A.X < 0.0));

      function Inside (W : Float; A, B : Point) return Boolean is
        (W > 0.0 or else (W = 0.0 and then Top_Left (A, B)));

      --  The texel nearest U, V of a W by H texture, clamped to its edge.
      function Texel (U, V : Float; W, H : Positive) return Natural is
         TX : constant Integer := Integer (Float'Floor (U * Float (W)));
         TY : constant Integer := Integer (Float'Floor (V * Float (H)));
      begin
         return Integer'Min (H - 1, Integer'Max (0, TY)) * W + Integer'Min (W - 1, Integer'Max (0, TX));
      end Texel;

      function Coverage (U, V : Float) return Float is
      begin
         if Atlas_Bytes = 0 then
            return 0.0;
         end if;
         declare
            Index : constant Natural := Texel (U, V, Batch.Atlas_Width, Batch.Atlas_Height);
            Data : constant System.Address := System.Storage_Elements."+"
              (Batch.Atlas_Pixels, System.Storage_Elements.Storage_Offset (Index));
            Value : Interfaces.Unsigned_8 with Import, Address => Data;
         begin
            return (if Index < Atlas_Bytes then Float (Value) / 255.0 else 0.0);
         end;
      end Coverage;

      --  A picture's texel: its colour in linear light and its opacity.
      procedure Picture
        (Source : Texture_Source; U, V : Float; Color : out Resolved; Found : out Boolean)
      is
      begin
         Found := False;
         if Source = Texture_Dynamic then
            declare
               D : Guikit.Draw.Image_Quad renames Batch.Dynamic;

               --  Read smoothly, as the renderer's sampler does: between the
               --  four texels round the place, each as near as it weighs.
               X  : constant Float := U * Float (D.Width) - 0.5;
               Y  : constant Float := V * Float (D.Height) - 0.5;
               X0 : constant Integer := Integer (Float'Floor (X));
               Y0 : constant Integer := Integer (Float'Floor (Y));

               procedure Add (TX, TY : Integer; Weight : Float) is
                  Index : constant Natural :=
                    (Integer'Min (D.Height - 1, Integer'Max (0, TY)) * D.Width
                     + Integer'Min (D.Width - 1, Integer'Max (0, TX))) * 4;
               begin
                  Color.R := Color.R + Weight * Decoded (Guikit.Shared_Bytes.Element (D.Pixels, Index + 1));
                  Color.G := Color.G + Weight * Decoded (Guikit.Shared_Bytes.Element (D.Pixels, Index + 2));
                  Color.B := Color.B + Weight * Decoded (Guikit.Shared_Bytes.Element (D.Pixels, Index + 3));
                  Color.A :=
                    Color.A + Weight * Float (Guikit.Shared_Bytes.Element (D.Pixels, Index + 4)) / 255.0;
               end Add;

               Right : constant Float := X - Float (X0);
               Down  : constant Float := Y - Float (Y0);
            begin
               if D.Width * D.Height * 4 <= Guikit.Shared_Bytes.Length (D.Pixels) then
                  Color := (others => <>);
                  Add (X0, Y0, (1.0 - Right) * (1.0 - Down));
                  Add (X0 + 1, Y0, Right * (1.0 - Down));
                  Add (X0, Y0 + 1, (1.0 - Right) * Down);
                  Add (X0 + 1, Y0 + 1, Right * Down);
                  Found := True;
               end if;
            end;
         elsif Batch.Icon_Atlas_Width > 0 and then Batch.Icon_Atlas_Height > 0 then
            declare
               Channels : constant Positive := (if Batch.Icon_Atlas_Channels = 4 then 4 else 1);
               Index : constant Natural := Texel (U, V, Batch.Icon_Atlas_Width, Batch.Icon_Atlas_Height) * Channels;
            begin
               if Index + Channels <= Guikit.Shared_Bytes.Length (Batch.Icon_Atlas_Pixels) then
                  if Channels = 4 then
                     Color := (Decoded (Guikit.Shared_Bytes.Element (Batch.Icon_Atlas_Pixels, Index + 1)),
                               Decoded (Guikit.Shared_Bytes.Element (Batch.Icon_Atlas_Pixels, Index + 2)),
                               Decoded (Guikit.Shared_Bytes.Element (Batch.Icon_Atlas_Pixels, Index + 3)),
                               Float (Guikit.Shared_Bytes.Element (Batch.Icon_Atlas_Pixels, Index + 4)) / 255.0);
                  else
                     --  A one-channel texture reads as red, opaque.
                     Color := (Float (Guikit.Shared_Bytes.Element (Batch.Icon_Atlas_Pixels, Index + 1)) / 255.0,
                               0.0, 0.0, 1.0);
                  end if;
                  Found := True;
               end if;
            end;
         end if;
      end Picture;

      --  A corner in pixels, on the grid of 1/256 pixel a rasterizer snaps to
      --  (eight bits of subpixel precision).
      function Place (V : Vertex) return Point is
        (Float'Rounding ((V.X + 1.0) * 0.5 * Float (Width) * 256.0) / 256.0,
         Float'Rounding ((1.0 - V.Y) * 0.5 * Float (Height) * 256.0) / 256.0);

      procedure Fill (V0, V1, V2 : Vertex) is
         P0 : constant Point := Place (V0);
         P1 : Point := Place (V1);
         P2 : Point := Place (V2);
         T1 : Vertex := V1;
         T2 : Vertex := V2;
         Area : Float := Edge (P0, P1, P2);
         Base : constant Resolved := Colors (V0.Color);
         Alpha : constant Float := Base.A * V0.Alpha;
      begin
         if Area = 0.0 or else not (Area'Valid) then
            return;
         elsif Area < 0.0 then
            --  Wound the other way: inside is then on the positive side.
            declare
               P : constant Point := P1;
               T : constant Vertex := T1;
            begin
               P1 := P2;
               P2 := P;
               T1 := T2;
               T2 := T;
               Area := -Area;
            end;
         end if;
         declare
            Left : constant Integer :=
              Integer'Max (0, Integer (Float'Floor (Float'Min (P0.X, Float'Min (P1.X, P2.X)))));
            Right : constant Integer :=
              Integer'Min (Width - 1, Integer (Float'Ceiling (Float'Max (P0.X, Float'Max (P1.X, P2.X)))));
            Top : constant Integer :=
              Integer'Max (0, Integer (Float'Floor (Float'Min (P0.Y, Float'Min (P1.Y, P2.Y)))));
            Bottom : constant Integer :=
              Integer'Min (Height - 1, Integer (Float'Ceiling (Float'Max (P0.Y, Float'Max (P1.Y, P2.Y)))));
         begin
            for Y in Top .. Bottom loop
               for X in Left .. Right loop
                  declare
                     C : constant Point := (Float (X) + 0.5, Float (Y) + 0.5);
                     W0 : constant Float := Edge (P1, P2, C);
                     W1 : constant Float := Edge (P2, P0, C);
                     W2 : constant Float := Edge (P0, P1, C);
                  begin
                     if Inside (W0, P1, P2) and then Inside (W1, P2, P0) and then Inside (W2, P0, P1) then
                        declare
                           Source : Resolved := (Base.R, Base.G, Base.B, Alpha);
                           U : constant Float := (W0 * V0.U + W1 * T1.U + W2 * T2.U) / Area;
                           V : constant Float := (W0 * V0.V + W1 * T1.V + W2 * T2.V) / Area;
                           Found : Boolean := True;
                           Texture : Resolved;
                        begin
                           if V0.Textured then
                              if V0.Texture in Texture_Icon_Atlas | Texture_Dynamic then
                                 Picture (V0.Texture, U, V, Texture, Found);
                                 Source := (Texture.R, Texture.G, Texture.B, Texture.A * Alpha);
                              else
                                 Source.A := Coverage (U, V) * Alpha;
                              end if;
                           end if;
                           if Found and then Source.A > 0.0 then
                              declare
                                 D : Linear_Pixel renames Frame (Y * Width + X);
                                 A : constant Float := Float'Min (1.0, Source.A);
                              begin
                                 D := (Source.R * A + D.R * (1.0 - A), Source.G * A + D.G * (1.0 - A),
                                       Source.B * A + D.B * (1.0 - A));
                              end;
                           end if;
                        end;
                     end if;
                  end;
               end loop;
            end loop;
         end;
      end Fill;

      Next : Positive := 1;
   begin
      for Role in Colors'Range loop
         declare
            P : constant Guikit.Draw.Palette_Color := Guikit.Draw.Color_For (Role, Batch.Palette_Theme);
         begin
            Colors (Role) := (To_Linear (P.R), To_Linear (P.G), To_Linear (P.B), P.A);
         end;
      end loop;
      --  Present_Frame's clear colour, in linear light.
      Frame.all := [others => (0.08, 0.09, 0.10)];
      while Next + 2 <= Batch.Vertices.Last_Index loop
         Fill (Batch.Vertices (Next), Batch.Vertices (Next + 1), Batch.Vertices (Next + 2));
         Next := Next + 3;
      end loop;
      for I in Frame'Range loop
         declare
            O : constant Natural := Pixels'First + I * 4;
         begin
            Pixels (O) := To_Encoded (Frame (I).R);
            Pixels (O + 1) := To_Encoded (Frame (I).G);
            Pixels (O + 2) := To_Encoded (Frame (I).B);
            Pixels (O + 3) := 255;
         end;
      end loop;
      Free (Frame);
   exception
      when others =>
         Free (Frame);
         raise;
   end Paint;

end Guikit.Vulkan.Software;
