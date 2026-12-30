with Interfaces;

package body Guikit.Picture_Scaling is

   --  One source pixel's share in a wanted one, along one side.
   type Share is record
      From   : Natural := 0;
      Weight : Float := 0.0;
   end record;

   type Share_Array is array (Natural range <>) of Share;
   type Start_Array is array (Natural range <>) of Natural;

   --  Along one side: pixel P is made of Shares (Starts (P) .. Starts (P + 1) - 1).
   type Side_Plan (Last_Share, To : Natural) is record
      Shares : Share_Array (0 .. Last_Share);
      Starts : Start_Array (0 .. To);
      Used   : Natural := 0;
   end record;

   procedure Add (Plan : in out Side_Plan; From : Natural; Weight : Float) is
   begin
      Plan.Shares (Plan.Used) := (From => From, Weight => Weight);
      Plan.Used := Plan.Used + 1;
   end Add;

   --  What each of To pixels takes of From: the stretch it covers where the
   --  side shrinks, its two nearest neighbours where it grows.
   function Planned (From, To : Positive) return Side_Plan is
      Step   : constant Long_Float := Long_Float (From) / Long_Float (To);
      --  A pixel shares its first and last source pixel with its neighbours.
      Result : Side_Plan (Last_Share => From + 2 * To, To => To);
   begin
      for Pixel in 0 .. To - 1 loop
         Result.Starts (Pixel) := Result.Used;
         if From > To then
            declare
               Low  : constant Long_Float := Long_Float (Pixel) * Step;
               High : constant Long_Float := Long_Float'Min (Long_Float (From), Low + Step);
               At_Pixel : Natural := Natural'Min (From - 1, Natural (Long_Float'Floor (Low)));
            begin
               while At_Pixel < From and then Long_Float (At_Pixel) < High loop
                  declare
                     Covered : constant Long_Float :=
                       Long_Float'Min (High, Long_Float (At_Pixel + 1))
                       - Long_Float'Max (Low, Long_Float (At_Pixel));
                  begin
                     if Covered > 0.0 then
                        Add (Result, At_Pixel, Float (Covered / Step));
                     end if;
                  end;
                  At_Pixel := At_Pixel + 1;
               end loop;
            end;
         else
            declare
               Centre : constant Long_Float :=
                 Long_Float'Max (0.0, (Long_Float (Pixel) + 0.5) * Step - 0.5);
               Left   : constant Natural := Natural'Min (From - 1, Natural (Long_Float'Floor (Centre)));
               Right  : constant Natural := Natural'Min (From - 1, Left + 1);
               Beyond : constant Float := Float (Centre - Long_Float (Left));
            begin
               Add (Result, Left, 1.0 - Beyond);
               if Beyond > 0.0 then
                  Add (Result, Right, Beyond);
               end if;
            end;
         end if;
      end loop;
      Result.Starts (To) := Result.Used;
      return Result;
   end Planned;

   function Scaled
     (Source    : Guikit.Shared_Bytes.Bytes;
      Width     : Positive;
      Height    : Positive;
      To_Width  : Positive;
      To_Height : Positive)
      return Guikit.Shared_Bytes.Bytes
   is
      --  A pixel's red, green and blue times its opacity, and the opacity.
      type Pixel_Sum is array (0 .. 3) of Float;
      type Row_Sums is array (0 .. To_Width - 1) of Pixel_Sum;

      Across : constant Side_Plan := Planned (Width, To_Width);
      Down   : constant Side_Plan := Planned (Height, To_Height);

      --  Source row Which of From at the wanted width.
      procedure Read_Row (From : Guikit.Shared_Bytes.Byte_Buffer; Which : Natural; Row : out Row_Sums) is
         Row_Start : constant Natural := Which * Width * 4;
         Sum       : Pixel_Sum;
      begin
         for X in Row'Range loop
            Sum := [others => 0.0];
            for S in Across.Starts (X) .. Across.Starts (X + 1) - 1 loop
               declare
                  Part    : constant Share := Across.Shares (S);
                  At_Red  : constant Positive := Row_Start + Part.From * 4 + 1;
                  Opacity : constant Float :=
                    Part.Weight * Float (From (At_Red + 3));
               begin
                  for Channel in 0 .. 2 loop
                     Sum (Channel) := Sum (Channel)
                       + Opacity * Float (From (At_Red + Channel));
                  end loop;
                  Sum (3) := Sum (3) + Opacity;
               end;
            end loop;
            Row (X) := Sum;
         end loop;
      end Read_Row;

      function To_Byte (Value : Float) return Interfaces.Unsigned_8 is
        (Interfaces.Unsigned_8 (Float'Max (0.0, Float'Min (255.0, Float'Rounding (Value)))));

      procedure Resize (From : Guikit.Shared_Bytes.Byte_Buffer; Data : out Guikit.Shared_Bytes.Byte_Buffer) is
         --  The source rows read last: neighbours share theirs.
         Rows   : array (0 .. 1) of Row_Sums;
         Held   : array (0 .. 1) of Integer := [others => -1];
         Sum    : Row_Sums;
         Target : Positive := Data'First;
      begin
         for Y in 0 .. To_Height - 1 loop
            Sum := [others => [others => 0.0]];
            for S in Down.Starts (Y) .. Down.Starts (Y + 1) - 1 loop
               declare
                  Part : constant Share := Down.Shares (S);
                  Slot : constant Natural := Part.From mod 2;
               begin
                  if Held (Slot) /= Part.From then
                     Read_Row (From, Part.From, Rows (Slot));
                     Held (Slot) := Part.From;
                  end if;
                  for X in Sum'Range loop
                     for Channel in Pixel_Sum'Range loop
                        Sum (X) (Channel) := Sum (X) (Channel) + Part.Weight * Rows (Slot) (X) (Channel);
                     end loop;
                  end loop;
               end;
            end loop;
            for Pixel of Sum loop
               for Channel in 0 .. 2 loop
                  Data (Target + Channel) := (if Pixel (3) > 0.0 then To_Byte (Pixel (Channel) / Pixel (3)) else 0);
               end loop;
               Data (Target + 3) := To_Byte (Pixel (3));
               Target := Target + 4;
            end loop;
         end loop;
      end Resize;

      procedure Fill (Data : out Guikit.Shared_Bytes.Byte_Buffer) is
         procedure Read (From : Guikit.Shared_Bytes.Byte_Buffer) is
         begin
            Resize (From, Data);
         end Read;
      begin
         Guikit.Shared_Bytes.Query (Source, Read'Access);
      end Fill;
   begin
      if Width = To_Width and then Height = To_Height then
         return Source;
      end if;
      return Guikit.Shared_Bytes.Create (To_Width * To_Height * 4, Fill'Access);
   end Scaled;

end Guikit.Picture_Scaling;
