with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.Layout;

--  A reusable item grid: the file-listing surface shared by a file manager and
--  similar list/grid views. This is the geometry and hit-testing foundation;
--  rendering and rename-field editing are layered on in later revisions.
--
--  The grid owns no selection or rename state -- the consumer passes the current
--  state in and the grid reports which item a pointer lands on. Layout is a plain
--  table of per-item rectangles (Item_Layout) that both the renderer and the
--  hit-tests read, so a click always resolves to the item that was drawn.
package Guikit.Item_Grid is

   --  How the grid arranges items: a compact single-line icon+label row
   --  (Icons_Small), a large centred icon over a wrapped label (Icons_Large),
   --  or a multi-column table (Details).
   type View_Kind is (Icons_Small, Icons_Large, Details);

   --  The grid's spacing in pixels, for a consumer that lays out or hit-tests
   --  around it: between cells, inside a cell, between an icon and its
   --  label, above and below a details row's text, and inside a details
   --  column.
   Main_Grid_Gap          : constant Natural := 8;
   Item_Content_Padding   : constant Natural := 4;
   Item_Icon_Text_Gap     : constant Natural := 6;
   Details_Row_Padding    : constant Natural := 4;
   Details_Column_Padding : constant Natural := 6;

   --  The width of a small-icons cell at Guikit.Layout.Reference_Line_Height:
   --  room for the icon, its gap and about a dozen characters of label.
   Small_Icon_Cell_Width : constant Natural := 216;

   --  The spacing above at a line height, as the grid draws it between its
   --  columns (rows have none: a cell's padding is their spacing): it grows
   --  with the text past Guikit.Layout.Reference_Line_Height (a 2x display,
   --  a larger font).
   --
   --  @param Line_Height The line height in use.
   --  @return The scaled spacing.
   function Grid_Gap (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (Main_Grid_Gap, Line_Height));
   --  @param Line_Height The line height in use.
   --  @return The padding inside a cell.
   function Content_Padding (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (Item_Content_Padding, Line_Height));
   --  @param Line_Height The line height in use.
   --  @return The gap between an icon and its label.
   function Icon_Text_Gap (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (Item_Icon_Text_Gap, Line_Height));
   --  @param Line_Height The line height in use.
   --  @return The padding above and below a details row's text.
   function Row_Padding (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (Details_Row_Padding, Line_Height));
   --  @param Line_Height The line height in use.
   --  @return The padding inside a details column.
   function Column_Padding (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (Details_Column_Padding, Line_Height));
   --  @param Line_Height The line height in use.
   --  @return The width of a small-icons cell, grown with the text like its
   --  padding and icon so the label keeps the same number of characters.
   function Small_Cell_Width (Line_Height : Positive) return Natural is
     (Guikit.Layout.Scaled (Small_Icon_Cell_Width, Line_Height));

   --  The range an icon zoom (Cell_Metrics_For) is held to, in percent.
   Min_Icon_Zoom : constant := 50;
   Max_Icon_Zoom : constant := 300;
   --  The size of one item cell in a given view: the cell box, the icon box
   --  inside it, and whether this is a "large" (icon-above-label) cell.
   type Cell_Metrics is record
      Width     : Natural := 0;
      Height    : Natural := 0;
      Icon_Size : Natural := 0;
      Large     : Boolean := False;
   end record;

   --  The cell metrics for one view. In Details the cell spans the full main
   --  width; the icon views scale with the line height (Small_Cell_Width,
   --  multiples of the line height for Icons_Large). Icon_Zoom sizes the
   --  icon in percent of the view's own (a file manager's Ctrl + wheel):
   --  the cell grows or shrinks around it, its text the same size.
   --
   --  @param View The grid view.
   --  @param Main_Width Available content width in pixels (used by Details).
   --  @param Line_Height Text line height in pixels.
   --  @param Icon_Zoom The icon's size in percent of the view's own; at least
   --    Min_Icon_Zoom and at most Max_Icon_Zoom count.
   --  @return The cell metrics.
   function Cell_Metrics_For
     (View        : View_Kind;
      Main_Width  : Natural;
      Line_Height : Positive;
      Icon_Zoom   : Positive := 100)
      return Cell_Metrics;

   --  How many cells Cell_Width wide, with the grid gap between them, fit
   --  side by side in Main_Width: the icon views' columns, which a consumer
   --  scrolling or revealing items must count as Place_Layout does.
   --
   --  @param Main_Width Available content width in pixels.
   --  @param Cell_Width The cell width (Cell_Metrics_For).
   --  @param Line_Height Text line height in pixels.
   --  @return The column count; at least one.
   function Grid_Columns (Main_Width : Natural; Cell_Width : Positive; Line_Height : Positive) return Positive;

   --  The height of the Details column header Place_Layout leaves above the
   --  rows: one padded line, at most the whole area.
   --
   --  @param Content_Height The content area's height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @return The header height in pixels.
   function Details_Header_Height (Content_Height : Natural; Line_Height : Positive) return Natural;

   --  Per-item geometry for one visible row/cell: the cell rectangle, the icon
   --  box, the primary text box, and -- in a details view -- each column's x and
   --  width. Visible_Index is the one-based index into the consumer's visible
   --  item list, or 0 for a non-selectable row such as a group header.
   type Item_Layout is record
      Visible_Index     : Natural := 0;
      X                 : Natural := 0;
      Y                 : Natural := 0;
      Width             : Natural := 0;
      Height            : Natural := 0;
      Icon_X            : Natural := 0;
      Icon_Y            : Natural := 0;
      Icon_Size         : Natural := 0;
      Text_X            : Natural := 0;
      Text_Y            : Natural := 0;
      Text_Width        : Natural := 0;
      Name_X            : Natural := 0;
      Name_Width        : Natural := 0;
      Modified_X        : Natural := 0;
      Modified_Width    : Natural := 0;
      Size_X            : Natural := 0;
      Size_Width        : Natural := 0;
      Filetype_X        : Natural := 0;
      Filetype_Width    : Natural := 0;
      Created_X         : Natural := 0;
      Created_Width     : Natural := 0;
      Permissions_X     : Natural := 0;
      Permissions_Width : Natural := 0;
   end record;

   package Item_Layout_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Item_Layout);

   --  A neutral per-item input to layout: its one-based visible index (0 for a
   --  non-selectable group-header row), whether it is a group header, and its
   --  label (measured for large-icon text centring).
   type Layout_Item is record
      Visible_Index : Natural := 0;
      Group_Header  : Boolean := False;
      Label         : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   package Layout_Item_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Layout_Item);

   --  The details-view columns in their fixed logical order.
   type Detail_Column is
     (Name_Column, Modified_Column, Size_Column, Filetype_Column, Created_Column, Permissions_Column);

   type Column_Bounds is record
      X     : Natural := 0;
      Width : Natural := 0;
   end record;

   type Detail_Column_Bounds is array (Detail_Column) of Column_Bounds;

   --  Lay every item into its cell (icon views) or row (Details) rectangle,
   --  offset by the scroll. The caller supplies the content rectangle, the
   --  scroll offset in pixels, and -- for Details -- the precomputed column
   --  bounds; the grid does the pure per-item geometry. An item not wholly on
   --  screen gets an all-zero cell (its visible index too) so callers skip it.
   --
   --  @param Items The visible items in order (including group-header rows).
   --  @param View The grid view.
   --  @param Content_X Content area left edge in pixels.
   --  @param Content_Y Content area top edge in pixels.
   --  @param Content_W Content area width in pixels.
   --  @param Content_H Content area height in pixels.
   --  @param Columns Details column bounds (ignored for the icon views).
   --  @param Scroll_Pixels Vertical scroll offset in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Icon_Zoom The icons' size in percent of the view's own (Cell_Metrics_For).
   --  @return The per-item layout table.
   function Calculate_Layout
     (Items         : Layout_Item_Vectors.Vector;
      View          : View_Kind;
      Content_X     : Natural;
      Content_Y     : Natural;
      Content_W     : Natural;
      Content_H     : Natural;
      Columns       : Detail_Column_Bounds;
      Scroll_Pixels : Natural;
      Line_Height   : Positive := 20;
      Icon_Zoom     : Positive := 100)
      return Item_Layout_Vectors.Vector;

   --  Calculate_Layout over items read through accessors, so a caller with
   --  its own item list need not copy every label into a Layout_Item vector:
   --  only the cells on screen read their label.
   --
   --  @param Count Number of items (including group-header rows).
   --  @param Visible_Index_At An item's one-based visible index.
   --  @param Is_Header_At Whether an item is a group-header row.
   --  @param Label_At An item's label.
   --  @param View The grid view.
   --  @param Content_X Content area left edge in pixels.
   --  @param Content_Y Content area top edge in pixels.
   --  @param Content_W Content area width in pixels.
   --  @param Content_H Content area height in pixels.
   --  @param Columns Details column bounds (ignored for the icon views).
   --  @param Scroll_Pixels Vertical scroll offset in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Icon_Zoom The icons' size in percent of the view's own (Cell_Metrics_For).
   --  @return The per-item layout table, one cell per item in order.
   function Calculate_Layout
     (Count            : Natural;
      Visible_Index_At : not null access function (Position : Positive) return Natural;
      Is_Header_At     : not null access function (Position : Positive) return Boolean;
      Label_At         : not null access function (Position : Positive) return String;
      View             : View_Kind;
      Content_X        : Natural;
      Content_Y        : Natural;
      Content_W        : Natural;
      Content_H        : Natural;
      Columns          : Detail_Column_Bounds;
      Scroll_Pixels    : Natural;
      Line_Height      : Positive := 20;
      Icon_Zoom        : Positive := 100)
      return Item_Layout_Vectors.Vector;

   --  How far apart the rows of a view are, in pixels. Only whole rows are
   --  laid out, so a consumer scrolls by multiples of this.
   --  @param View The grid view.
   --  @param Content_W Content area width in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Icon_Zoom The icons' size in percent of the view's own (Cell_Metrics_For).
   --  @return The row step in pixels.
   function Row_Step
     (View        : View_Kind;
      Content_W   : Natural;
      Line_Height : Positive := 20;
      Icon_Zoom   : Positive := 100)
      return Positive;

   --  How many whole rows of a view the content area shows at once.
   --  @param View The grid view.
   --  @param Content_W Content area width in pixels.
   --  @param Content_H Content area height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Icon_Zoom The icons' size in percent of the view's own (Cell_Metrics_For).
   --  @return Rows in view; 0 when not even one fits.
   function Rows_In_View
     (View        : View_Kind;
      Content_W   : Natural;
      Content_H   : Natural;
      Line_Height : Positive := 20;
      Icon_Zoom   : Positive := 100)
      return Natural;

   --  The greatest scroll offset of Count items: the one that puts the last
   --  row at the bottom of the area. A multiple of Row_Step.
   --  @param Count Number of items (including group-header rows).
   --  @param View The grid view.
   --  @param Content_W Content area width in pixels.
   --  @param Content_H Content area height in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Icon_Zoom The icons' size in percent of the view's own (Cell_Metrics_For).
   --  @return The offset in pixels; 0 when everything fits.
   function Max_Scroll
     (Count       : Natural;
      View        : View_Kind;
      Content_W   : Natural;
      Content_H   : Natural;
      Line_Height : Positive := 20;
      Icon_Zoom   : Positive := 100)
      return Natural;

   --  The scroll offset that shows the item at Position whole: Scroll_Pixels
   --  (brought to a whole row) when it already is, otherwise just far enough
   --  that its row is the first or the last in view.
   --  @param Position The item's one-based position.
   --  @param View The grid view.
   --  @param Content_W Content area width in pixels.
   --  @param Content_H Content area height in pixels.
   --  @param Scroll_Pixels The current scroll offset in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Icon_Zoom The icons' size in percent of the view's own (Cell_Metrics_For).
   --  @return The offset in pixels, a multiple of Row_Step.
   function Scroll_Revealing
     (Position      : Positive;
      View          : View_Kind;
      Content_W     : Natural;
      Content_H     : Natural;
      Scroll_Pixels : Natural;
      Line_Height   : Positive := 20;
      Icon_Zoom     : Positive := 100)
      return Natural;

   --  The cells on screen only, in position order: Cells (I) is the cell of
   --  position First + I - 1. Every other position has no area, as in
   --  Calculate_Layout, but gets no entry: a frame over a large folder
   --  neither allocates nor walks the items scrolled out of view.
   type Placed_Layout is record
      First : Positive := 1;
      Cells : Item_Layout_Vectors.Vector;
   end record;

   --  The last position Layout places; First - 1 when it places none.
   --
   --  @param Layout A placed layout.
   --  @return The position of its last cell.
   function Last (Layout : Placed_Layout) return Natural is
     (Layout.First + Natural (Layout.Cells.Length) - 1);

   --  The cell of a position: its placed cell, or the all-zero cell of a
   --  position not on screen.
   --
   --  @param Layout A placed layout.
   --  @param Position One-based item position.
   --  @return The position's cell.
   function Cell_At
     (Layout   : Placed_Layout;
      Position : Positive)
      return Item_Layout is
     (if Position >= Layout.First and then Position <= Last (Layout)
      then Layout.Cells (Position - Layout.First + 1)
      else (others => <>));

   --  Calculate_Layout's cells on screen, without the off-screen ones: the
   --  same geometry, in a Placed_Layout.
   --
   --  @param Count Number of items (including group-header rows).
   --  @param Visible_Index_At An item's one-based visible index.
   --  @param Is_Header_At Whether an item is a group-header row.
   --  @param Label_At An item's label (asked only of cells on screen).
   --  @param View The grid view.
   --  @param Content_X Content area left edge in pixels.
   --  @param Content_Y Content area top edge in pixels.
   --  @param Content_W Content area width in pixels.
   --  @param Content_H Content area height in pixels.
   --  @param Columns Details column bounds (ignored for the icon views).
   --  @param Scroll_Pixels Vertical scroll offset in pixels.
   --  @param Line_Height Text line height in pixels.
   --  @param Icon_Zoom The icons' size in percent of the view's own (Cell_Metrics_For).
   --  @return The cells on screen and the position of the first.
   function Place_Layout
     (Count            : Natural;
      Visible_Index_At : not null access function (Position : Positive) return Natural;
      Is_Header_At     : not null access function (Position : Positive) return Boolean;
      Label_At         : not null access function (Position : Positive) return String;
      View             : View_Kind;
      Content_X        : Natural;
      Content_Y        : Natural;
      Content_W        : Natural;
      Content_H        : Natural;
      Columns          : Detail_Column_Bounds;
      Scroll_Pixels    : Natural;
      Line_Height      : Positive := 20;
      Icon_Zoom        : Positive := 100)
      return Placed_Layout;

   --  One-based visible indices, used to carry hit-test results (e.g. the items
   --  a marquee rectangle covers) back to the consumer's selection logic.
   package Visible_Index_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Positive);

   --  Which background an item cell shows. In the caller's priority order a cell
   --  is at most one of these; No_Background leaves the cell bare.
   type Background_Kind is (No_Background, Alternate, Hovered, Selected, Drop_Target);

   --  Paint one item cell's background into Rectangles: the plain fill for
   --  hover; the selected fill and a left accent stripe for a selected cell;
   --  the hover fill, a one-pixel border in the selection colour and a left
   --  accent stripe for a drop target; or the alternate-row fill. Everything
   --  is clipped to the drawable rectangle.
   --
   --  @param Rectangles Rectangle command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Cell The cell geometry (X/Y/Width/Height are used).
   --  @param Kind Which background to paint.
   --  @param Selection_Color The accent: a selected cell's stripe, a drop
   --    target's border and stripe.
   --  @param Hover_Color Hover and drop-target fill colour: for an item in a
   --    list, Guikit.Draw.Hovered_Item_Color, quieter than a button's hover.
   --  @param Selected_Color A selected cell's fill: quieter than the accent
   --    (Guikit.Draw.Selected_Item_Color), so the text on it stays the thing read.
   --  @param Alternate_Color Striped alternate-row fill colour.
   --  @param Line_Height The line height the cell is laid out for; the accent
   --    stripes (3 and 4 px at Guikit.Layout.Reference_Line_Height) scale with it.
   --  @param Selection_Stripe Whether a selected cell has the accent stripe at
   --    its leading edge: it marks a row of a list, and on a cell of an icon
   --    grid, a block, it reads as a border on one side.
   procedure Draw_Item_Background
     (Rectangles      : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width      : Natural;
      Clip_Height     : Natural;
      Cell            : Item_Layout;
      Kind            : Background_Kind;
      Selection_Color : Guikit.Draw.Render_Color;
      Hover_Color     : Guikit.Draw.Render_Color;
      Selected_Color  : Guikit.Draw.Render_Color;
      Alternate_Color : Guikit.Draw.Render_Color;
      Line_Height     : Positive := Guikit.Layout.Reference_Line_Height;
      Selection_Stripe : Boolean := True);

   --  Emit a text command fitted to a box: measured against the box width in
   --  display columns and, when Fit, truncated on a codepoint boundary with a
   --  trailing ellipsis. The box is clipped to the drawable rectangle; an empty
   --  result emits nothing.
   --
   --  @param Text_Commands Text command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Text box left edge in pixels.
   --  @param Y Text box top edge in pixels.
   --  @param Width Text box width in pixels.
   --  @param Height Text box height in pixels.
   --  @param Text The text to draw.
   --  @param Color Text colour.
   --  @param Line_Height Text line height in pixels (drives column width).
   --  @param Fit Whether to truncate to the box width with an ellipsis.
   --  @param Italic Whether to render italic.
   --  @param Cut_Columns The cells of bidi laid-out text cut off its left
   --  (Guikit.Draw.Text_Command.Cut_Columns): a scrolled text field's
   --  Guikit.Text_Fields.View.Cut_Columns; Guikit.Draw.Auto_Cut otherwise.
   procedure Draw_Fitted_Text
     (Text_Commands : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      X             : Natural;
      Y             : Natural;
      Width         : Natural;
      Height        : Natural;
      Text          : Ada.Strings.Unbounded.Unbounded_String;
      Color         : Guikit.Draw.Render_Color;
      Line_Height   : Positive;
      Fit           : Boolean := True;
      Italic        : Boolean := False;
      Cut_Columns   : Natural := Guikit.Draw.Auto_Cut);

   --  Draw a grouping band-header row: a subdued fill, a muted fitted caption at
   --  the cell's text box, a one-pixel bottom separator, and a non-selectable
   --  accessibility node.
   --
   --  @param Rectangles Rectangle command vector.
   --  @param Text_Commands Text command vector.
   --  @param Accessibility Accessibility node vector.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Cell The group-header row geometry.
   --  @param Label The band caption.
   --  @param Line_Height Text line height in pixels.
   --  @param Background_Color Subdued row fill colour.
   --  @param Label_Color Muted caption colour.
   --  @param Border_Color Bottom separator colour.
   procedure Draw_Group_Header
     (Rectangles       : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands    : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility    : in out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Clip_Width       : Natural;
      Clip_Height      : Natural;
      Cell             : Item_Layout;
      Label            : Ada.Strings.Unbounded.Unbounded_String;
      Line_Height      : Positive;
      Background_Color : Guikit.Draw.Render_Color;
      Label_Color      : Guikit.Draw.Render_Color;
      Border_Color     : Guikit.Draw.Render_Color);

   --  Draw a details-view data row: a one-pixel bottom separator and the five
   --  optional columns, each fitted to its padded column box and dimmed+italic
   --  when Dim, with a hover tooltip on the time columns when their tooltip text
   --  is non-empty. A column of zero width is skipped. The caller supplies the
   --  already-formatted column strings.
   --
   --  @param Rectangles Rectangle command vector.
   --  @param Text_Commands Text command vector.
   --  @param Tooltips Tooltip command vector.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Cell The row geometry (column x/width fields are used).
   --  @param Line_Height Text line height in pixels.
   --  @param Modified Formatted modified-time column value.
   --  @param Size Formatted size column value.
   --  @param Filetype Formatted filetype column value.
   --  @param Created Formatted created-time column value.
   --  @param Permissions Formatted permissions column value.
   --  @param Modified_Tooltip Hover tooltip for the modified column, or empty.
   --  @param Created_Tooltip Hover tooltip for the created column, or empty.
   --  @param Dim Whether the row is dimmed (e.g. a cut item): italic + Dim_Color.
   --  @param Value_Color Normal column text colour.
   --  @param Dim_Color Dimmed column text colour.
   --  @param Border_Color Bottom separator colour.
   --  @param Rule Whether the bottom separator is drawn: a list whose rows
   --  alternate in shade is ruled already, and reads lighter without it.
   procedure Draw_Details_Row
     (Rectangles       : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands    : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Tooltips         : in out Guikit.Draw.Tooltip_Command_Vectors.Vector;
      Clip_Width       : Natural;
      Clip_Height      : Natural;
      Cell             : Item_Layout;
      Line_Height      : Positive;
      Modified         : Ada.Strings.Unbounded.Unbounded_String;
      Size             : Ada.Strings.Unbounded.Unbounded_String;
      Filetype         : Ada.Strings.Unbounded.Unbounded_String;
      Created          : Ada.Strings.Unbounded.Unbounded_String;
      Permissions      : Ada.Strings.Unbounded.Unbounded_String;
      Modified_Tooltip : Ada.Strings.Unbounded.Unbounded_String;
      Created_Tooltip  : Ada.Strings.Unbounded.Unbounded_String;
      Dim              : Boolean;
      Value_Color      : Guikit.Draw.Render_Color;
      Dim_Color        : Guikit.Draw.Render_Color;
      Border_Color     : Guikit.Draw.Render_Color;
      Rule             : Boolean := True);

   --  The Anchor of a name field with no text selected (Draw_Name_Field).
   No_Text_Selection : constant Natural := Natural'Last;

   --  The horizontal extent (x and width) of a cell's editable name field. In
   --  the large-icons view the field spans the inner cell width while renaming
   --  (a long edited name will not fit the narrow centred label); otherwise it
   --  is the cell's text box.
   --
   --  @param Cell The item cell geometry.
   --  @param View The grid view.
   --  @param Renaming Whether this cell is being renamed.
   --  @param Field_X Out: field left edge in pixels.
   --  @param Field_W Out: field width in pixels.
   --  @param Line_Height The line height the grid was laid out with.
   procedure Rename_Field_Extent
     (Cell        : Item_Layout;
      View        : View_Kind;
      Renaming    : Boolean;
      Field_X     : out Natural;
      Field_W     : out Natural;
      Line_Height : Positive := Guikit.Layout.Reference_Line_Height);

   --  Draw an item's name: the fitted label (Text is the edited value while
   --  renaming, otherwise the name), dimmed and italic for a cut item, plus --
   --  when renaming with the field focused -- a cell border, a focus ring, and a
   --  text caret at the byte offset Cursor. A focused rename field is not
   --  fitted: it skips Guikit.Layout.Input_Scroll_Columns leading columns so
   --  the caret stays visible and clips the rest to the field, which is the
   --  offset a consumer's click-to-caret mapping must apply too.
   --
   --  @param Rectangles Rectangle command vector.
   --  @param Text_Commands Text command vector.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Cell The item cell geometry.
   --  @param View The grid view.
   --  @param Renaming Whether this cell is being renamed.
   --  @param Focused Whether the rename field has keyboard focus.
   --  @param Dim Whether the item is dimmed (cut): italic + Dim_Color.
   --  @param Text The label text (edited value when renaming, else the name).
   --  @param Cursor Caret byte offset into Text (used when renaming + focused).
   --  @param Line_Height Text line height in pixels.
   --  @param Text_Color Normal label colour.
   --  @param Dim_Color Dimmed label colour.
   --  @param Border_Color Rename field border colour.
   --  @param Focus_Ring_Color Focus ring colour.
   --  @param Caret_Color Caret colour.
   --  @param Has_Glyph Whether the fonts the text is drawn with draw a code
   --  point, so the caret stands where the drawn text has it
   --  (Guikit.Text_Fields); null asks Guikit.Bidi.Can_Draw_Form, which
   --  answers for the fonts Guikit.Text draws with.
   --  @param Anchor The other end of the selected text, a byte offset into
   --  Text: what lies between it and Cursor is highlighted in a focused
   --  rename field. No_Text_Selection, or the caret's own offset, selects
   --  nothing.
   --  @param Selected_Text_Color The highlight behind selected text.
   procedure Draw_Name_Field
     (Rectangles       : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands    : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width       : Natural;
      Clip_Height      : Natural;
      Cell             : Item_Layout;
      View             : View_Kind;
      Renaming         : Boolean;
      Focused          : Boolean;
      Dim              : Boolean;
      Text             : Ada.Strings.Unbounded.Unbounded_String;
      Cursor           : Natural;
      Line_Height      : Positive;
      Text_Color       : Guikit.Draw.Render_Color;
      Dim_Color        : Guikit.Draw.Render_Color;
      Border_Color     : Guikit.Draw.Render_Color;
      Focus_Ring_Color : Guikit.Draw.Render_Color;
      Caret_Color      : Guikit.Draw.Render_Color;
      Has_Glyph        : access function (Codepoint : Natural) return Boolean := null;
      Anchor           : Natural := No_Text_Selection;
      Selected_Text_Color : Guikit.Draw.Render_Color := Guikit.Draw.Selection_Color);

   --  Draw an item's corner indicators over its icon: a favorite star glyph in
   --  the top-left corner and a filled color-label dot in the bottom-right. Each
   --  is drawn only when its flag is set and the cell has an icon.
   --
   --  @param Rectangles Rectangle command vector.
   --  @param Text_Commands Text command vector.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Cell The item cell geometry (icon box is used).
   --  @param Line_Height Text line height in pixels.
   --  @param Favorite Whether to draw the favorite star.
   --  @param Star_Glyph The star glyph text.
   --  @param Star_Color The star colour.
   --  @param Has_Label Whether to draw the color-label dot.
   --  @param Label_Color The label dot colour.
   procedure Draw_Item_Indicators
     (Rectangles    : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Cell          : Item_Layout;
      Line_Height   : Positive;
      Favorite      : Boolean;
      Star_Glyph    : Ada.Strings.Unbounded.Unbounded_String;
      Star_Color    : Guikit.Draw.Render_Color;
      Has_Label     : Boolean;
      Label_Color   : Guikit.Draw.Render_Color);

   --  The visible index of the item whose cell rectangle contains (X, Y), or 0
   --  when the point is over no item (empty space or a group header).
   --
   --  @param Items Per-item layout table.
   --  @param X Pointer x coordinate in pixels.
   --  @param Y Pointer y coordinate in pixels.
   --  @return The one-based visible index, or 0.
   function Item_At
     (Items : Item_Layout_Vectors.Vector;
      X     : Natural;
      Y     : Natural)
      return Natural;

   --  Item_At over a placed layout's cells.
   --
   --  @param Layout Placed layout.
   --  @param X Pointer x coordinate in pixels.
   --  @param Y Pointer y coordinate in pixels.
   --  @return The one-based visible index, or 0.
   function Item_At
     (Layout : Placed_Layout;
      X      : Natural;
      Y      : Natural)
      return Natural;

   --  Normalise a marquee drag from its press point (Start) and current pointer
   --  into a canonical rectangle, so drags in any direction give the same rect.
   --
   --  @param Start_X Press-point x in pixels.
   --  @param Start_Y Press-point y in pixels.
   --  @param Current_X Current pointer x in pixels.
   --  @param Current_Y Current pointer y in pixels.
   --  @param X Out: rectangle left edge.
   --  @param Y Out: rectangle top edge.
   --  @param Width Out: rectangle width.
   --  @param Height Out: rectangle height.
   procedure Marquee_Rect
     (Start_X   : Natural;
      Start_Y   : Natural;
      Current_X : Natural;
      Current_Y : Natural;
      X         : out Natural;
      Y         : out Natural;
      Width     : out Natural;
      Height    : out Natural);

   --  The visible indices of every item whose cell overlaps the rectangle. A
   --  zero-area rectangle (a plain click, no drag) overlaps nothing, so it never
   --  selects via this path.
   --
   --  @param Items Per-item layout table.
   --  @param X Rectangle left edge in pixels.
   --  @param Y Rectangle top edge in pixels.
   --  @param Width Rectangle width in pixels.
   --  @param Height Rectangle height in pixels.
   --  @return The covered visible indices, in layout order.
   function Items_In_Rect
     (Items  : Item_Layout_Vectors.Vector;
      X      : Natural;
      Y      : Natural;
      Width  : Natural;
      Height : Natural)
      return Visible_Index_Vectors.Vector;

   --  Items_In_Rect over a placed layout's cells.
   --
   --  @param Layout Placed layout.
   --  @param X Rectangle left edge in pixels.
   --  @param Y Rectangle top edge in pixels.
   --  @param Width Rectangle width in pixels.
   --  @param Height Rectangle height in pixels.
   --  @return The covered visible indices, in layout order.
   function Items_In_Rect
     (Layout : Placed_Layout;
      X      : Natural;
      Y      : Natural;
      Width  : Natural;
      Height : Natural)
      return Visible_Index_Vectors.Vector;

end Guikit.Item_Grid;
