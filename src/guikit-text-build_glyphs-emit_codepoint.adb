separate (Guikit.Text.Build_Glyphs)
procedure Emit_Codepoint
  (Glyphs            : in out Glyph_Command_Vectors.Vector;
   Overlay           : Boolean;
   Text              : Text_Command;
   Decoded_Codepoint : Natural;
   Unit_Width        : Natural;
   Origin_X          : Float;
   Cell_Y            : Float)
is
   --  Whether a letter stands in the middle of its cells: Hebrew, Thai and
   --  Lao ones, those of rare scripts (Guikit.Rare_Scripts) and broad ones
   --  (Guikit.Utf8.Is_Broad_Letter). They come from faces of
   --  letters of differing widths and join nothing; at its cell's left edge a
   --  narrow vav had all of its room on one side.
   function Is_Centred (Code : Natural) return Boolean is
     (Code in 16#05D0# .. 16#05F4# | 16#FB1D# .. 16#FB4F# | 16#0E01# .. 16#0EDF#
      or else Guikit.Utf8.Is_Broad_Letter (Code)
      or else Guikit.Rare_Scripts."/=" (Guikit.Rare_Scripts.Block_Of (Code), Guikit.Rare_Scripts.No_Block));

   Codepoint : Textrender.Codepoint;
   Metrics   : Textrender.Glyph_Metric;
   Placement : Textrender.Glyph_Placement;
   Status    : Textrender.Status_Code;
   In_Colour : Boolean := False;
begin
   --  A font may have a shape for these, as for the soft hyphen.
   if Guikit.Utf8.Is_Invisible_Codepoint (Decoded_Codepoint) then
      return;
   end if;
   Codepoint := Textrender.Codepoint (Decoded_Codepoint);
   Seek_Rare_Font (Decoded_Codepoint);

   --  A codepoint of two cells is a picture where a font has one. One of a
   --  single cell, a sun or a telephone, is a symbol of the text unless the
   --  text asks for the picture (U+FE0F, which makes it two cells): the
   --  picture, reduced to the cell, only where no font has the symbol.
   if Unit_Width /= 2 then
      Status :=
        Textrender.Get_Glyph
          (R.Backend, Codepoint, Metrics,
           Style => (if Text.Italic then Textrender.Italic else Textrender.Regular));
   end if;
   if (Unit_Width = 2 or else Status /= Textrender.Success or else Metrics.W = 0)
     and then Textrender.Has_Colour_Glyph (R.Backend, Codepoint)
   then
      In_Colour :=
        Emit_Colour_Glyph
          ([Codepoint],
           Origin_X,
           Cell_Y,
           Overlay,
           Units => Positive'Max (1, Unit_Width));
   end if;

   if In_Colour then
      --  Drawn as an icon; leave nothing for the glyph pass.
      Metrics :=
        (X => 0, Y => 0, W => 0, H => 0,
         U0 => 0.0, V0 => 0.0, U1 => 0.0, V1 => 0.0,
         Advance_X => 0.0, Bearing_X => 0.0, Bearing_Y => 0.0);
      Status := Textrender.Success;
   elsif Unit_Width = 2 then
      Status :=
        Textrender.Get_Glyph
          (R.Backend, Codepoint, Metrics,
           Style => (if Text.Italic then Textrender.Italic else Textrender.Regular));
   end if;

   if not In_Colour and then Status /= Textrender.Success then
      if Unit_Width > 0 then
         Result.Missing_Glyph_Count := Sat_Add (Result.Missing_Glyph_Count, 1);
         Codepoint := Textrender.Codepoint (Character'Pos ('?'));
         Status :=
           Textrender.Get_Glyph
             (R.Backend, Codepoint, Metrics,
              Style => (if Text.Italic then Textrender.Italic else Textrender.Regular));
         if Status /= Textrender.Success then
            Metrics :=
              (X => 0, Y => 0, W => 0, H => 0,
               U0 => 0.0, V0 => 0.0, U1 => 0.0, V1 => 0.0,
               Advance_X => 0.0, Bearing_X => 0.0, Bearing_Y => 0.0);
         end if;
      else
         if Guikit.Utf8.Is_Required_Zero_Width_Codepoint (Decoded_Codepoint) then
            Result.Missing_Glyph_Count := Sat_Add (Result.Missing_Glyph_Count, 1);
         end if;
         Metrics :=
           (X => 0, Y => 0, W => 0, H => 0,
            U0 => 0.0, V0 => 0.0, U1 => 0.0, V1 => 0.0,
            Advance_X => 0.0, Bearing_X => 0.0, Bearing_Y => 0.0);
      end if;
   end if;

   Note_Atlas_Generation;

   if Unit_Width > 0 then
      Attached :=
        (Base    => Integer (Codepoint),
         Advance => Metrics.Advance_X,
         Shift   =>
           (if Is_Centred (Natural (Codepoint))
            then (Float (Sat_Mul (Unit_Width, R.Cell_Width)) - Metrics.Advance_X) / 2.0
            else 0.0),
         others  => <>);
   elsif Metrics.W > 0 then
      Attach_Mark (Codepoint, Metrics);
   end if;

   if Metrics.W > 0 and then Metrics.H > 0 then
      declare

         --  How much of the box a fitted glyph fills, before
         --  rounding: 86% of the tighter of the two axes.
         Box_Fit  : constant Float :=
           (if Text.Scale_To_Box
            then Float'Max
              (1.0,
               0.86 * Float'Min
                 (Float (Text.Width) / Float (Metrics.W),
                  Float (Text.Height) / Float (Metrics.H)))
            else 1.0);

         --  Whole numbers only, because the atlas is sampled
         --  with FILTER_NEAREST. A fractional magnification
         --  duplicates some source columns and not others: at
         --  1.29x an 8-pixel glyph becomes 10 pixels by using
         --  two of its columns twice, which on a diagonal like
         --  the close button's multiplication sign makes one
         --  stroke visibly thicker than the other. At a whole
         --  factor every source pixel becomes the same size
         --  block and the shape survives; below 2x that means
         --  drawing it at its rasterized size, which is sharp
         --  rather than merely bigger.
         --
         --  Linear filtering would be the other answer and is
         --  not available per quad: the sampler is fixed in the
         --  descriptor set, the shaders are embedded SPIR-V
         --  with no source to branch in, and making the one
         --  sampler linear would soften every 1:1 glyph in the
         --  interface to fix magnified ones.
         Scale    : constant Float := Float (Natural (Float'Floor (Box_Fit)));
         Scaled_W : constant Float := Float (Metrics.W) * Scale;
         Scaled_H : constant Float := Float (Metrics.H) * Scale;
         Draw_X   : Float;
         Draw_Y   : Float;
      begin
         Placement :=
           (if Unit_Width > 0
            then Textrender.Place_Glyph_In_Cell (R.Backend, Metrics, Origin_X + Attached.Shift, Cell_Y)
            else Textrender.Place_Glyph_In_Cell
                   (R.Backend, Metrics, Origin_X + Attached.Shift + Attached.Mark_X, Cell_Y + Attached.Mark_Y));
         if Text.Scale_To_Box then
            Draw_X := Float (Text.X) + (Float (Text.Width) - Scaled_W) / 2.0;
            Draw_Y := Float (Text.Y) + (Float (Text.Height) - Scaled_H) / 2.0;
         elsif Decoded_Codepoint = 16#2026# then
            --  Snap the ellipsis to the left of its cell so it
            --  hugs the preceding character.
            Draw_X := Origin_X;
            Draw_Y := Placement.Y;
         else
            Draw_X := Placement.X;
            Draw_Y := Placement.Y;
         end if;
         Glyphs.Append
           (Glyph_Command'
              (X         => Pixel_Snapped (Draw_X),
               Y         => Pixel_Snapped (Draw_Y),
               Width     => Pixel_Snapped (Scaled_W),
               Height    => Pixel_Snapped (Scaled_H),
               U0        => Metrics.U0,
               V0        => Metrics.V0,
               U1        => Metrics.U1,
               V1        => Metrics.V1,
               Color     => Text.Color,
               Codepoint => Natural (Codepoint),
               Atlas_X   => Metrics.X,
               Atlas_Y   => Metrics.Y,
               Atlas_W   => Metrics.W,
               Atlas_H   => Metrics.H));
      end;
   end if;
end Emit_Codepoint;
