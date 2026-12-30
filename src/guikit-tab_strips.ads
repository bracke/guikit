--  @summary
--  Tab geometry for native Guikit windows, independent of the application's model.
package Guikit.Tab_Strips is
   --  Tab widths in logical pixels, in display order.
   type Sizes is array (Positive range <>) of Natural;

   --  Calculate the visible tab count before drawing the strip.
   --  @param Span Available width, including navigation buttons.
   --  @param Count Total tab count.
   --  @return Number of tabs that fit at the reference minimum width.
   function Visible_Count (Span : Natural; Count : Positive) return Positive;

   --  Limit long tabs to a common cap while keeping shorter labels intact.
   --  @param Span Available width after reserving buttons.
   --  @param Widths Preferred widths, clamped to share the available space.
   procedure Fit (Span : Natural; Widths : in out Sizes);
end Guikit.Tab_Strips;
