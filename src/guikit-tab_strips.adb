package body Guikit.Tab_Strips is
   function Visible_Count (Span : Natural; Count : Positive) return Positive is
     (if (Span - 32) / Count < 120 and then Count > 1 then Integer'Max (1, (Span - 96) / 120) else Count);

   procedure Fit (Span : Natural; Widths : in out Sizes) is
      Low : Natural := 0;
      High : Natural := Span;
      Cap : Natural;
      Total : Long_Long_Integer;
   begin
      while Low < High loop
         Cap := High - (High - Low) / 2;
         Total := 0;
         for Size of Widths loop
            Total := Total + Long_Long_Integer (Integer'Min (Cap, Size));
         end loop;
         if Total <= Long_Long_Integer (Span) then
            Low := Cap;
         else
            High := Cap - 1;
         end if;
      end loop;
      for Size of Widths loop
         Size := Integer'Min (Size, Low);
      end loop;
   end Fit;
end Guikit.Tab_Strips;
