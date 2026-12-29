--  Generic GUI layout geometry, free of any file-manager domain dependency.
--
--  This package holds the pure geometry shared by the toolbar, bottom bar,
--  filter bar, and settings pane: the region/rect/layout record types and the
--  calculators that turn window dimensions and pixel measurements into control
--  rectangles. Nothing here depends on the application model, commands, or
--  localization; callers that need localized labels measure them (with
--  Label_Pixel_Width) and pass the resulting pixel widths in, so the geometry
--  stays domain-free and the compiler can enforce the boundary.

with Ada.Containers.Vectors;

package Guikit.Layout is

   --  Inset around bottom bar contents in reference pixels.
   Bottom_Bar_Padding : constant Natural := 4;

   --  Inset around sort menu entries in reference pixels.
   Sort_Menu_Padding : constant Natural := 8;

   --  Space between a text field border and its contents in reference pixels.
   Input_Field_Padding : constant Natural := 8;

   --  Width allocated to one toolbar button in reference pixels.
   Toolbar_Button_Width : constant Natural := 32;

   --  Number of buttons in the standard toolbar.
   Toolbar_Button_Count : constant Natural := 7;

   --  The line height the fixed chrome sizes above were drawn for: a 16 px
   --  font. Chrome follows text from there: on a 2x display (or a larger
   --  font) a 40 px button next to doubled text would look half-size.
   Reference_Line_Height : constant Positive := 20;

   --  A chrome size in pixels, scaled with the line height it is drawn
   --  beside, never below Base.
   --
   --  @param Base Size at Reference_Line_Height.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return Base, grown in proportion to Line_Height past the reference.
   function Scaled
     (Base        : Natural;
      Line_Height : Positive)
      return Natural
   is (Natural
         (Long_Long_Integer'Min
            (Long_Long_Integer (Natural'Last),
             Long_Long_Integer (Base) * Long_Long_Integer (Positive'Max (Line_Height, Reference_Line_Height))
               / Long_Long_Integer (Reference_Line_Height))));

   --  Interior margin of the settings pane in reference pixels.
   Settings_Pane_Padding : constant Natural := 14;

   --  Vertical space between settings rows in reference pixels.
   Settings_Row_Gap      : constant Natural := 8;

   --  Return whether a horizontal coordinate lies inside a rectangle span.
   --
   --  @param X Horizontal coordinate to test.
   --  @param Start_X Left edge of the span.
   --  @param Rect_Width Span width in pixels (zero means empty).
   --  @return True when X is within [Start_X, Start_X + Rect_Width).
   function Within
     (X          : Natural;
      Start_X    : Natural;
      Rect_Width : Natural)
      return Boolean;

   --  Return whether a point lies inside a rectangle.
   --
   --  @param X Horizontal coordinate to test.
   --  @param Y Vertical coordinate to test.
   --  @param Rect_X Left edge of the rectangle.
   --  @param Rect_Y Top edge of the rectangle.
   --  @param Rect_Width Rectangle width in pixels (zero means empty).
   --  @param Rect_Height Rectangle height in pixels (zero means empty).
   --  @return True when the point is inside the rectangle.
   function Within_Rect
     (X           : Natural;
      Y           : Natural;
      Rect_X      : Natural;
      Rect_Y      : Natural;
      Rect_Width  : Natural;
      Rect_Height : Natural)
      return Boolean;

   --  Multiply two values, clamping at Natural'Last instead of overflowing.
   --
   --  @param Value First operand.
   --  @param Factor Second operand.
   --  @return Value * Factor, saturated to Natural'Last.
   function Saturating_Multiply
     (Value  : Natural;
      Factor : Natural)
      return Natural;

   --  Add two values, clamping at Natural'Last instead of overflowing.
   --
   --  @param Left First operand.
   --  @param Right Second operand.
   --  @return Left + Right, saturated to Natural'Last.
   function Saturating_Add
     (Left  : Natural;
      Right : Natural)
      return Natural;

   --  How far a panel's title and close button sit in from its top and
   --  right edges: 4 px at the reference line height, never under a quarter
   --  line.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The inset in pixels.
   function Panel_Edge_Inset (Line_Height : Positive) return Natural;

   --  The width a panel's close button takes from the right end of the row
   --  it sits in (a title, or a search field without one): the line-height
   --  square and Panel_Edge_Inset on both sides of it.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The reserved width in pixels.
   function Close_Button_Reserve (Line_Height : Positive) return Natural;

   --  A panel's top-right close (X) button: a line-height square.
   --
   --  @field Visible Whether this region should be drawn.
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   type Close_Button_Layout is record
      Visible : Boolean := False;
      X       : Natural := 0;
      Y       : Natural := 0;
      Width   : Natural := 0;
      Height  : Natural := 0;
   end record;

   --  The close button of a panel, Panel_Edge_Inset in from its top-right
   --  corner. The one rule every panel draws and hit-tests its close button
   --  by: Visible is False when the panel has no room for the inset on both
   --  sides of the square, and then the button is neither drawn nor hit.
   --
   --  @param Panel_X Panel left edge in pixels.
   --  @param Panel_Y Panel top edge in pixels.
   --  @param Panel_Width Panel width in pixels.
   --  @param Panel_Height Panel height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The button's rectangle; Visible is False when it does not fit.
   function Panel_Close_Button
     (Panel_X      : Natural;
      Panel_Y      : Natural;
      Panel_Width  : Natural;
      Panel_Height : Natural;
      Line_Height  : Positive)
      return Close_Button_Layout;

   --  How wide a text field's caret is.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The width in pixels.
   function Caret_Width (Line_Height : Positive) return Natural is
     (Natural'Max (1, Scaled (2, Line_Height)));

   --  The room between a field's edge and its text.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The padding in pixels.
   function Field_Padding (Line_Height : Positive) return Natural is
     (Scaled (Input_Field_Padding, Line_Height));

   --  The room between a list's, a menu's or a tree's edge and its labels.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The padding in pixels.
   function List_Padding (Line_Height : Positive) return Natural is (Scaled (8, Line_Height));

   --  How wide a scrollbar is (how thick, for one lying across): every
   --  scrollbar guikit or an application draws has this width, and a layout
   --  keeps this much room free for it. 16 px at Reference_Line_Height,
   --  scaled with the text.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The width in pixels.
   function Scrollbar_Width (Line_Height : Positive) return Natural is (Scaled (16, Line_Height));

   --  The least length of a scrollbar's thumb, so a long list's can still be
   --  taken hold of: what Calculate_Scrollbar_Thumb is given.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The length in pixels.
   function Scrollbar_Min_Thumb (Line_Height : Positive) return Natural is (Line_Height);

   --  Geometry of a scrollbar thumb within its track.
   type Scrollbar_Thumb is record
      Length : Natural := 0;  --  thumb extent along the track, in pixels
      Offset : Natural := 0;  --  thumb start, in pixels from the track's near edge
   end record;

   --  Compute a scrollbar thumb's length and offset within a track. Pairs with
   --  Guikit.Widgets.Draw_Scrollbar, which draws the resulting geometry.
   --
   --  The thumb length is proportional to the visible fraction of the content
   --  (Visible_Amount / Total_Amount), clamped to [Min_Length, Track_Length]; the
   --  offset is proportional to the scroll position. The amounts may be pixels or
   --  item counts as long as they share a unit. A zero-length result means the
   --  content fits and no scrollbar is needed.
   --
   --  @param Track_Length The scrollbar track extent in pixels.
   --  @param Visible_Amount The amount of content currently visible.
   --  @param Total_Amount The total amount of content.
   --  @param Scroll_Position The current scroll position.
   --  @param Max_Scroll The maximum scroll position.
   --  @param Min_Length The minimum thumb length in pixels.
   --  @return The thumb length and offset, both zero when the content fits.
   function Calculate_Scrollbar_Thumb
     (Track_Length    : Natural;
      Visible_Amount  : Natural;
      Total_Amount    : Natural;
      Scroll_Position : Natural;
      Max_Scroll      : Natural;
      Min_Length      : Natural)
      return Scrollbar_Thumb;

   --  The number of whole rows of Row_Height that fit in Available_Height (zero
   --  when either is zero) — a list viewport's fully-visible row count.
   --
   --  @param Available_Height The viewport height in pixels.
   --  @param Row_Height The height of one row in pixels.
   --  @return The count of fully visible rows.
   function Visible_Row_Count
     (Available_Height : Natural;
      Row_Height       : Natural)
      return Natural;

   --  Return the pixel width of a label measured in display cells.
   --
   --  The text is measured in display units (grapheme-approximating cells) and
   --  multiplied by the cell width, so callers can size controls to arbitrary
   --  plain strings without any localization or model dependency.
   --
   --  @param Text Label text to measure.
   --  @param Cell_W Pixel advance of one display cell.
   --  @return Label width in pixels, saturated to Natural'Last.
   function Label_Pixel_Width
     (Text   : String;
      Cell_W : Natural)
      return Natural;

   --  The height of a text button (Guikit.Widgets.Draw_Button): a line of
   --  text with the button's own room above and below it. Every text button
   --  is this high.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The height in pixels.
   function Button_Height (Line_Height : Positive) return Natural;

   --  The width of a text button: its label with the button's own room on
   --  both sides. A layout gives a button this width, or what room it has
   --  when that is less.
   --
   --  @param Label The button's label, localized.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The width in pixels.
   function Button_Width
     (Label       : String;
      Line_Height : Positive)
      return Natural;

   --  Set the shape of a text display cell: Width pixels wide for every
   --  Height pixels of line height. It is half the line height unless set,
   --  which just holds a monospace letter at the size guikit draws text. An
   --  application that draws guikit's text on a grid of its own (an editor
   --  whose cells are 10 by 18) sets that grid here, so what guikit fits to a
   --  width is what the application then draws.
   --
   --  Not task safe: call it once, at start, before any frame is built.
   --
   --  @param Width The cell's width, in the unit Height is given in.
   --  @param Height The line height that width belongs to.
   procedure Set_Cell_Shape (Width : Positive; Height : Positive);

   --  Return the horizontal pixel advance of one text display cell.
   --
   --  Both the caret renderer and the click-to-caret hit-test measure text with
   --  this single width so a click lands exactly on the cell the caret draws at.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return Pixel advance of one display cell (never zero).
   function Caret_Advance_Width
     (Line_Height : Positive := 20)
      return Positive;

   --  Display columns a focused single-line input scrolls off its left edge
   --  so the caret stays visible: typing at the end of a long value would
   --  otherwise happen past the field's right edge. Stateless, so drawing and
   --  click-to-caret mapping derive the same offset from the same caret and
   --  width.
   --
   --  @param Caret_Column Display columns before the caret.
   --  @param Text_Width Pixel width available to the text.
   --  @param Line_Height Text line height in pixels.
   --  @return Columns hidden on the left; zero when the caret already fits.
   function Input_Scroll_Columns
     (Caret_Column : Natural;
      Text_Width   : Natural;
      Line_Height  : Positive)
      return Natural;

   --  Return the toolbar input-field height including vertical padding.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return Height of toolbar input fields.
   function Toolbar_Input_Height
     (Line_Height : Positive := 20)
      return Natural;

   --  Return the toolbar input-field Y coordinate inside the toolbar.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return Vertical origin of toolbar input fields.
   function Toolbar_Input_Y
     (Line_Height : Positive := 20)
      return Natural;

   --  Horizontal bounds of the three toolbar groups.
   --
   --  @field Left_X Left edge of the left toolbar group in pixels.
   --  @field Left_Width Width of the left toolbar group in pixels.
   --  @field Middle_X Left edge of the middle toolbar group in pixels.
   --  @field Middle_Width Width of the middle toolbar group in pixels.
   --  @field Right_X Left edge of the right toolbar group in pixels.
   --  @field Right_Width Width of the right toolbar group in pixels.
   type Toolbar_Layout is record
      Left_X       : Natural := 0;
      Left_Width   : Natural := 0;
      Middle_X     : Natural := 0;
      Middle_Width : Natural := 0;
      Right_X      : Natural := 0;
      Right_Width  : Natural := 0;
      --  One left-section button at full width (Toolbar_Button_Width, scaled).
      Button_Width : Natural := Toolbar_Button_Width;
   end record;

   --  Rectangle of the filter-bar search-scope chip. The chip is a small
   --  clickable control right-aligned inside the toolbar's right (filter)
   --  section; the filter input field is narrowed to end before it. Visible is
   --  False when the right section is too narrow to host the chip alongside a
   --  usable input field, in which case the chip is neither drawn nor hit-tested.
   --
   --  @field Visible Whether this region should be drawn.
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   type Scope_Chip_Region is record
      Visible : Boolean := False;
      X       : Natural := 0;
      Y       : Natural := 0;
      Width   : Natural := 0;
      Height  : Natural := 0;
   end record;

   --  Return the filter-bar search-scope chip rectangle for a toolbar layout.
   --
   --  @param Toolbar Toolbar layout containing the right (filter) section.
   --  @param Chip_Width Caller-measured chip width (sized to its label so it is
   --         never abbreviated); the chip hides when it plus a minimum input
   --         does not fit, or when Chip_Width is zero. A chip that fits is as
   --         wide as the input beside it, or as its label when that is wider.
   --  @param Line_Height Text line height in pixels.
   --  @return Chip rectangle, with Visible reflecting whether it fits.
   function Filter_Scope_Chip_Region_Of
     (Toolbar     : Toolbar_Layout;
      Chip_Width  : Natural;
      Line_Height : Positive := 20)
      return Scope_Chip_Region;

   --  The space around the toolbar's input boxes, scaled with the text like
   --  the rest of the toolbar chrome: the path field's inset at both ends of
   --  the middle section, so one margin separates it from the filter field
   --  (which starts at its section's edge); the gap between the filter field
   --  and the scope chip; and the chip's distance from the window's edge.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return The margin in pixels.
   function Toolbar_Field_Margin (Line_Height : Positive) return Natural;

   --  Where the filter input field starts: at the right section's left edge.
   --  The path field ends one margin before that edge, so the filter field
   --  stands one margin from the path field, as it stands one margin from
   --  the scope chip on its other side.
   --
   --  @param Toolbar Toolbar layout containing the right (filter) section.
   --  @return The filter field's left edge in pixels.
   function Filter_Input_Field_X (Toolbar : Toolbar_Layout) return Natural is (Toolbar.Right_X);

   --  Return the width of the filter input field once the scope chip has been
   --  carved out of the toolbar's right section, matching the renderer's layout:
   --  from Filter_Input_Field_X to one margin before the chip (or before the
   --  window's edge when the chip is hidden).
   --
   --  @param Toolbar Toolbar layout containing the right (filter) section.
   --  @param Chip_Width Caller-measured chip width (see Filter_Scope_Chip_Region_Of).
   --  @param Line_Height Text line height in pixels.
   --  @return Filter input field width in pixels (never negative).
   function Filter_Input_Field_Width
     (Toolbar     : Toolbar_Layout;
      Chip_Width  : Natural;
      Line_Height : Positive := 20)
      return Natural;

   --  Horizontal bounds of view controls and information areas.
   --
   --  @field View_Mode_X Left edge of the view selector in pixels.
   --  @field View_Mode_Width Width of the view selector in pixels.
   --  @field Sort_Button_X Left edge of the sort button in pixels.
   --  @field Sort_Button_Width Width of the sort button in pixels.
   --  @field Info_X Left edge of the information area in pixels.
   --  @field Info_Width Width of the information area in pixels.
   --  @field Info_Pane_X Left edge of the info pane in pixels.
   --  @field Info_Pane_Width Width of the info pane in pixels.
   type Bottom_Bar_Layout is record
      View_Mode_X          : Natural := 0;
      View_Mode_Width      : Natural := 0;
      Sort_Button_X        : Natural := 0;
      Sort_Button_Width    : Natural := 0;
      Info_X               : Natural := 0;
      Info_Width           : Natural := 0;
      Info_Pane_X          : Natural := 0;
      Info_Pane_Width      : Natural := 0;
   end record;

   --  Positions of the add and remove buttons and their combined extent.
   --
   --  @field Add_Button_X Left edge of the add button in pixels.
   --  @field Add_Button_Width Width of the add button in pixels.
   --  @field Remove_Button_X Left edge of the remove button in pixels.
   --  @field Remove_Button_Width Width of the remove button in pixels.
   --  @field Total_X Left edge of the combined button area in pixels.
   --  @field Total_Width Width of the combined button area in pixels.
   type Settings_Entry_Button_Layout is record
      Add_Button_X       : Natural := 0;
      Add_Button_Width   : Natural := 0;
      Remove_Button_X    : Natural := 0;
      Remove_Button_Width : Natural := 0;
      Total_X            : Natural := 0;
      Total_Width        : Natural := 0;
   end record;

   --  Positions of two settings actions and their combined extent.
   --
   --  @field First_Button_X Left edge of the first button in pixels.
   --  @field First_Button_Width Width of the first button in pixels.
   --  @field Second_Button_X Left edge of the second button in pixels.
   --  @field Second_Button_Width Width of the second button in pixels.
   --  @field Total_X Left edge of the combined button area in pixels.
   --  @field Total_Width Width of the combined button area in pixels.
   type Settings_Action_Button_Layout is record
      First_Button_X       : Natural := 0;
      First_Button_Width   : Natural := 0;
      Second_Button_X      : Natural := 0;
      Second_Button_Width  : Natural := 0;
      Total_X              : Natural := 0;
      Total_Width          : Natural := 0;
   end record;

   --  Settings panel bounds and the inset area available for text.
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   --  @field Text_X Left edge of the text in pixels.
   --  @field Text_Y Top edge of the text in pixels.
   --  @field Text_Width Width of the text in pixels.
   type Settings_Pane_Layout is record
      X          : Natural := 0;
      Y          : Natural := 0;
      Width      : Natural := 0;
      Height     : Natural := 0;
      Text_X     : Natural := 0;
      Text_Y     : Natural := 0;
      Text_Width : Natural := 0;
   end record;

   --  Calculate toolbar section widths for a window.
   --
   --  @param Width Window width in pixels.
   --  @param Line_Height Line height the toolbar's text uses; buttons scale with it.
   --  @return Three-section toolbar layout.
   function Calculate_Toolbar_Layout
     (Width       : Natural;
      Line_Height : Positive := Reference_Line_Height)
      return Toolbar_Layout;

   --  Return the X coordinate of a left-toolbar button.
   --
   --  @param Toolbar Toolbar layout containing the left section.
   --  @param Button_Index Zero-based left-toolbar button index.
   --  @return Button X coordinate.
   function Toolbar_Left_Button_X
     (Toolbar      : Toolbar_Layout;
      Button_Index : Natural)
      return Natural;

   --  Return the width of a left-toolbar button.
   --
   --  @param Toolbar Toolbar layout containing the left section.
   --  @param Button_Index Zero-based left-toolbar button index.
   --  @return Button width in pixels.
   function Toolbar_Left_Button_Width
     (Toolbar      : Toolbar_Layout;
      Button_Index : Natural)
      return Natural;

   --  How far below the middle of its box a toolbar glyph is drawn, in
   --  pixels at Reference_Line_Height: letters sit lower in a line than its
   --  middle, and a glyph beside them goes with them.
   Toolbar_Icon_Drop : constant := 2;

   --  Where a toolbar button's parts are: the box it shows while it is
   --  pointed at, pressed or on, and its glyph's square.
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   --  @field Icon_X Left edge of the icon in pixels.
   --  @field Icon_Y Top edge of the icon in pixels.
   --  @field Icon_Size Side length of the icon in pixels.
   type Toolbar_Button_Area is record
      X, Y, Width, Height       : Natural := 0;
      Icon_X, Icon_Y, Icon_Size : Natural := 0;
   end record;

   --  A toolbar button's parts in the room it takes in the bar.
   --
   --  @param X The room's left edge.
   --  @param Y The room's top edge.
   --  @param Width The room's width.
   --  @param Height The room's height.
   --  @param Line_Height Text line height in pixels.
   --  @param Group_Before A group of buttons begins with this one, which
   --    leaves a wider gap before it.
   --  @param Group_After A group ends with it, likewise after it.
   --  @return Its parts; none without room.
   function Toolbar_Button_Area_Of
     (X            : Natural;
      Y            : Natural;
      Width        : Natural;
      Height       : Natural;
      Line_Height  : Positive := Reference_Line_Height;
      Group_Before : Boolean := False;
      Group_After  : Boolean := False)
      return Toolbar_Button_Area;

   --  The room between a hover tooltip's edge and its text.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The padding in pixels.
   function Tooltip_Padding (Line_Height : Positive) return Natural is (Scaled (6, Line_Height));

   --  How close to the frame's edge a hover tooltip comes.
   --
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The margin in pixels.
   function Tooltip_Margin (Line_Height : Positive) return Natural is (Scaled (4, Line_Height));

   --  Calculate bottom-bar section and button rectangles.
   --
   --  Callers measure the localized short labels themselves (with
   --  Label_Pixel_Width) and pass their pixel widths in, keeping this geometry
   --  free of any localization dependency.
   --
   --  @param Width Window width in pixels.
   --  @param Small_Label_Width Pixel width of the small-icons label.
   --  @param Large_Label_Width Pixel width of the large-icons label.
   --  @param Details_Label_Width Pixel width of the details label.
   --  @param Sort_Label_Width Pixel width of the widest sort label.
   --  @param Info_Label_Width Pixel width of the info-toggle label.
   --  @param Line_Height Text line height in pixels.
   --  @param Pictured_Views Whether the view buttons show a picture, not
   --    their label: each is then as wide as a line-high picture needs,
   --    whatever its label's width.
   --  @return Three-section bottom-bar layout.
   function Calculate_Bottom_Bar_Layout
     (Width               : Natural;
      Small_Label_Width   : Natural;
      Large_Label_Width   : Natural;
      Details_Label_Width : Natural;
      Sort_Label_Width    : Natural;
      Info_Label_Width    : Natural;
      Line_Height         : Positive := 20;
      Pictured_Views      : Boolean := False)
      return Bottom_Bar_Layout;

   --  Calculate settings add/remove button rectangles.
   --
   --  Callers measure the localized button labels themselves (with
   --  Label_Pixel_Width) and pass their pixel widths in.
   --
   --  @param Pane_X Settings pane horizontal origin.
   --  @param Pane_Width Settings pane width in pixels.
   --  @param Add_Label_Width Pixel width of the add-button label.
   --  @param Remove_Label_Width Pixel width of the remove-button label.
   --  @param Line_Height Text line height; paddings and gaps scale with it.
   --  @return Right-aligned add/remove button layout.
   function Calculate_Settings_Entry_Button_Layout
     (Pane_X             : Natural;
      Pane_Width         : Natural;
      Add_Label_Width    : Natural;
      Remove_Label_Width : Natural;
      Line_Height        : Positive := Reference_Line_Height)
      return Settings_Entry_Button_Layout;

   --  Calculate settings reset/save button rectangles.
   --
   --  @param Text_X Settings pane text column origin.
   --  @param Text_Width Settings pane text column width.
   --  @param Line_Height Text line height; the gap scales with it.
   --  @return Two-column action button layout.
   function Calculate_Settings_Action_Button_Layout
     (Text_X      : Natural;
      Text_Width  : Natural;
      Line_Height : Positive := Reference_Line_Height)
      return Settings_Action_Button_Layout;

   --  Calculate settings pane and inner text rectangles.
   --
   --  @param Width Window width in pixels.
   --  @param Height Window height in pixels.
   --  @param Toolbar_Height Toolbar height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return Settings pane layout.
   function Calculate_Settings_Pane_Layout
     (Width          : Natural;
      Height         : Natural;
      Toolbar_Height : Natural;
      Line_Height    : Positive := 20)
      return Settings_Pane_Layout;

   --  Inner padding of a command-palette-style overlay panel, and the vertical
   --  padding inside each result row.
   Palette_Padding            : constant Natural := 8;

   --  Inset around a palette result in reference pixels.
   Palette_Result_Row_Padding : constant Natural := 4;

   --  The title band a titled palette reserves above its search box: one
   --  line and the palette padding. The component draws it; a caller that
   --  hit-tests the palette lays it out with the same band.
   --
   --  @param Line_Height Text line height in pixels.
   --  @return The band's height in pixels.
   function Palette_Title_Height (Line_Height : Positive) return Natural;

   --  Geometry of a searchable palette overlay: the outer panel, the search
   --  input box, the scrollable results region, and the height of one result
   --  row (which fits two text lines plus padding).
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   --  @field Search_X Left edge of the search field in pixels.
   --  @field Search_Y Top edge of the search field in pixels.
   --  @field Search_Width Width of the search field in pixels.
   --  @field Search_Height Height of the search field in pixels.
   --  @field Results_X Left edge of the results list in pixels.
   --  @field Results_Y Top edge of the results list in pixels.
   --  @field Results_Width Width of the results list in pixels.
   --  @field Results_Height Height of the results list in pixels.
   --  @field Row_Height Height of the row in pixels.
   type Palette_Layout is record
      X              : Natural := 0;
      Y              : Natural := 0;
      Width          : Natural := 0;
      Height         : Natural := 0;
      Search_X       : Natural := 0;
      Search_Y       : Natural := 0;
      Search_Width   : Natural := 0;
      Search_Height  : Natural := 0;
      Results_X      : Natural := 0;
      Results_Y      : Natural := 0;
      Results_Width  : Natural := 0;
      Results_Height : Natural := 0;
      Row_Height     : Natural := 0;
   end record;

   --  One laid-out result row: its one-based Result_Index into the full result
   --  list, its rectangle, and whether it is the highlighted / enabled row.
   --
   --  @field Result_Index One-based index in the ranked results.
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   --  @field Selected Whether this entry is selected.
   --  @field Enabled Whether this entry accepts input.
   type Palette_Result_Row is record
      Result_Index : Natural := 0;
      X            : Natural := 0;
      Y            : Natural := 0;
      Width        : Natural := 0;
      Height       : Natural := 0;
      Selected     : Boolean := False;
      Enabled      : Boolean := False;
   end record;

   --  Bounds and interaction state of visible results.
   package Palette_Result_Row_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Palette_Result_Row);

   --  Selectability flags in result order.
   package Palette_Enabled_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Boolean);

   --  Calculate a palette overlay's search and results rectangles from the
   --  command-overlay region of the window.
   --
   --  @param Command_X Left edge of the overlay region.
   --  @param Command_Y Top edge of the overlay region.
   --  @param Command_Width Width of the overlay region.
   --  @param Command_Height Height of the overlay region.
   --  @param Line_Height Text line height in pixels.
   --  @param Title_Height Height of a title band reserved at the top of the content
   --    (0 for none); the search box and results shift down by this amount.
   --  @return Palette panel, search and results geometry.
   function Calculate_Palette_Layout
     (Command_X      : Natural;
      Command_Y      : Natural;
      Command_Width  : Natural;
      Command_Height : Natural;
      Line_Height    : Positive := 20;
      Title_Height   : Natural  := 0)
      return Palette_Layout;

   --  Lay out the visible result rows for a palette, honouring the scroll
   --  offset and clipping to the results region.
   --
   --  @param Layout Palette geometry from Calculate_Palette_Layout.
   --  @param Enabled Per-result enabled flags (one entry per result, in order).
   --  @param Selected One-based index of the highlighted result (0 for none).
   --  @param Offset One-based-exclusive scroll offset (rows scrolled off the top).
   --  @return Visible result rows in result order.
   function Calculate_Palette_Result_Rows
     (Layout   : Palette_Layout;
      Enabled  : Palette_Enabled_Vectors.Vector;
      Selected : Natural;
      Offset   : Natural)
      return Palette_Result_Row_Vectors.Vector;

   --  Compute the scroll offset that keeps the selected result visible within a
   --  window of Visible_Rows rows, adjusting Current_Offset minimally: scroll up
   --  when the selection is above the window, down when below, and clamp so the
   --  last page stays full. A selection of zero (nothing highlighted) or no
   --  results yields offset zero.
   --
   --  @param Selected One-based index of the selected result, or 0 for none.
   --  @param Result_Count Total number of results.
   --  @param Visible_Rows Number of result rows visible at once.
   --  @param Current_Offset The current scroll offset (rows scrolled off the top).
   --  @return The adjusted scroll offset.
   function Scroll_Offset_For_Selection
     (Selected       : Natural;
      Result_Count   : Natural;
      Visible_Rows   : Natural;
      Current_Offset : Natural)
      return Natural;

end Guikit.Layout;
