with Ada.Strings.Unbounded;
with Guikit.Draw;
with Guikit.Layout;

package Guikit.Widgets is
   --  Domain-free drawing of simple, self-contained widgets.
   --
   --  Each procedure draws pixels for one visual widget by appending draw
   --  commands to caller-supplied Guikit.Draw command vectors. Everything a
   --  widget needs -- geometry (in pixels), clip bounds, and semantic colors --
   --  is passed explicitly, so this package has no dependency on any file-manager
   --  domain package (model, settings, localization, rendering, ...). Callers own
   --  all policy: they compute geometry, resolve theme colors, decide visibility,
   --  and register hit regions or accessibility nodes. The widget only emits the
   --  rectangles and text.
   --
   --  Coordinates and sizes are window pixels. Clip_Width and Clip_Height give
   --  the drawable window bounds; each emitted rectangle or text run is clipped to
   --  them and dropped when it would be empty, matching the renderer's primitives.

   --  The visible extent of a run [Start, Start + Size) clamped to [0, Limit),
   --  as the renderer clips: zero for a run that is empty or starts at or past
   --  Limit. Start + Size is never computed, so a huge or saturated Size
   --  cannot overflow. Every guikit component clips its boxes with it.
   --
   --  @param Start First pixel of the run.
   --  @param Size Length of the run in pixels.
   --  @param Limit Drawable extent in pixels.
   --  @return How many pixels of the run lie inside [0, Limit).
   function Clipped_Size (Start, Size, Limit : Natural) return Natural is
     (if Start >= Limit or else Size = 0 then 0 else Natural'Min (Size, Limit - Start));

   --  Text truncated to Capacity display columns with a trailing ellipsis
   --  (Guikit.Utf8.Fit_With_Ellipsis, the toolkit's one truncation rule);
   --  text that fits is returned unchanged.
   --
   --  @param Text Text to fit.
   --  @param Capacity Display columns available.
   --  @return The fitted text.
   function Fitted_Text (Text : Guikit.Draw.UString; Capacity : Natural) return Guikit.Draw.UString;

   --  Draw a focus ring: a one-pixel border around the given box, plus a
   --  second border one pixel outside it when the box is not flush against the
   --  top-left window edge. Emits into a base-layer rectangle vector.
   --
   --  @param Rectangles Rectangle command vector to append the ring to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Ring left edge in pixels.
   --  @param Y Ring top edge in pixels.
   --  @param Width Ring width in pixels; nothing is drawn when zero.
   --  @param Height Ring height in pixels; nothing is drawn when zero.
   procedure Draw_Focus_Ring
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural);

   --  Draw a one-pixel rectangular border (the four clipped edge rects) into a
   --  rectangle vector. Nothing is drawn when Width or Height is zero. Pass the
   --  base-layer or overlay-layer vector as Rectangles.
   --
   --  @param Rectangles Rectangle command vector to append the edges to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Border left edge in pixels.
   --  @param Y Border top edge in pixels.
   --  @param Width Border width in pixels; nothing is drawn when zero.
   --  @param Height Border height in pixels; nothing is drawn when zero.
   --  @param Color Border color.
   procedure Draw_Border
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Color       : Guikit.Draw.Render_Color);

   --  Draw a meter / progress bar: a full-width track rect and a left-aligned
   --  fill rect whose width is Filled_Num / Filled_Den of the track (clamped to
   --  the track; a zero or negative denominator fills it completely). The caller
   --  draws any border. Nothing is drawn when Width or Height is zero.
   --
   --  @param Rectangles Rectangle command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Meter left edge in pixels.
   --  @param Y Meter top edge in pixels.
   --  @param Width Track width in pixels; nothing is drawn when zero.
   --  @param Height Track height in pixels; nothing is drawn when zero.
   --  @param Filled_Num Numerator of the filled fraction.
   --  @param Filled_Den Denominator; <= 0 fills the whole track.
   --  @param Warning Whether the fill is in the warning colour, as for a disk nearly full.
   procedure Draw_Meter
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Filled_Num  : Long_Long_Integer;
      Filled_Den  : Long_Long_Integer;
      Warning     : Boolean := False);

   --  Draw a soft drop shadow along the bottom and right edges of a box,
   --  starting three pixels in from its corner: four nested L-shaped bands of
   --  Color, two pixels apart, so the shadow is darkest at the box and fades
   --  out over eight pixels. Those are the sizes at the reference line height
   --  (Guikit.Layout.Reference_Line_Height); they grow with Line_Height.
   --
   --  @param Rectangles Rectangle command vector to append the shadow to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Box left edge in pixels.
   --  @param Y Box top edge in pixels.
   --  @param Width Box width in pixels; nothing is drawn when zero.
   --  @param Height Box height in pixels; nothing is drawn when zero.
   --  @param Line_Height The line height of the text the box is drawn beside.
   procedure Draw_Drop_Shadow
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Line_Height : Positive);

   --  Draw a panel close button: a filled, bordered square with the close
   --  glyph centered inside it. The rectangles and the glyph are appended to
   --  the supplied vectors (pass the base or the overlay vectors to target the
   --  desired layer). The caller resolves the fill color from hover/press
   --  state, computes the glyph geometry and its visibility, and registers the
   --  accessibility node.
   --
   --  @param Rectangles Rectangle command vector for the box (fill + border).
   --  @param Text Text command vector for the glyph.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Button_X Button left edge in pixels.
   --  @param Button_Y Button top edge in pixels.
   --  @param Button_Width Button width in pixels.
   --  @param Button_Height Button height in pixels.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @param Hovered Whether the pointer is on it.
   --  @param Pressed Whether it is held down.
   procedure Draw_Close_Button
     (Rectangles    : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Button_X      : Natural;
      Button_Y      : Natural;
      Button_Width  : Natural;
      Button_Height : Natural;
      Line_Height   : Positive;
      Hovered       : Boolean := False;
      Pressed       : Boolean := False);

   --  Draw the standard scrollbar: a track and on it a thumb with three grip
   --  lines where it is long enough. Its width (Guikit.Layout.Scrollbar_Width),
   --  the thumb's inset and the colours are decided here; a caller passes where
   --  it stands and what Guikit.Layout.Calculate_Scrollbar_Thumb worked out,
   --  decides whether it shows, and owns the hit test.
   --
   --  @param Rectangles Rectangle command vector to append the scrollbar to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Track_X Left edge of the track in pixels.
   --  @param Track_Y Top edge of the track in pixels.
   --  @param Track_Length The track's length in pixels.
   --  @param Thumb The thumb's length and its offset along the track.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @param Room The most it may take across its width, in a narrow panel.
   --  @param Across Whether it lies along the bottom, scrolling sideways.
   procedure Draw_Scrollbar
     (Rectangles   : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width   : Natural;
      Clip_Height  : Natural;
      Track_X      : Natural;
      Track_Y      : Natural;
      Track_Length : Natural;
      Thumb        : Guikit.Layout.Scrollbar_Thumb;
      Line_Height  : Positive;
      Room         : Natural := Natural'Last;
      Across       : Boolean := False);

   --  Draw a floating menu panel's chrome: a filled body rectangle with a
   --  one-pixel border, emitted as the fill followed by the top, bottom, left
   --  and right border edges in that order. The bottom edge is skipped when
   --  Height is zero and the right edge when Width is zero, so a degenerate
   --  panel still paints its fill and the top/left edges. A drop shadow, if
   --  any, is a separate Draw_Drop_Shadow call in the caller. The caller
   --  computes the geometry, resolves the theme colors and registers the
   --  panel's accessibility node; the widget only emits the rectangles.
   --
   --  @param Rectangles Rectangle command vector for the fill and border.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Panel left edge in pixels.
   --  @param Y Panel top edge in pixels.
   --  @param Width Panel width in pixels.
   --  @param Height Panel height in pixels.
   procedure Draw_Menu_Panel
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural);

   --  Draw an editable input field's box chrome: a filled background rectangle
   --  with a one-pixel border, emitted as the fill followed by the top, left,
   --  bottom and right border edges in that order. Nothing is drawn when Width
   --  or Height is zero. This differs from Draw_Menu_Panel: the border edges are
   --  emitted top/left/bottom/right (not top/bottom/left/right) and a degenerate
   --  box paints nothing, matching the renderer's inline field boxes. The
   --  field's text, placeholder, caret, focus ring, and any adornments (favorite
   --  star, filter scope chip) are separate caller draws; the widget only emits
   --  the background fill and the border.
   --
   --  @param Rectangles Rectangle command vector for the fill and border.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Field left edge in pixels.
   --  @param Y Field top edge in pixels.
   --  @param Width Field width in pixels; nothing is drawn when zero.
   --  @param Height Field height in pixels; nothing is drawn when zero.
   --  @param Active Whether it is outlined as the one being typed in.
   --  @param Valid False when what is typed is refused.
   procedure Draw_Input_Field
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Active      : Boolean := False;
      Valid       : Boolean := True);

   --  Draw one row of a floating menu panel: either a command row or a group
   --  separator, selected by Is_Separator.
   --
   --  For a command row (Is_Separator = False): when Highlight is set, a
   --  full-row highlight rectangle at (Row_X, Row_Y, Row_Width, Row_Height) is
   --  painted first, then the label. Label_Text is the already localized and
   --  fitted label (empty draws no label, e.g. when it clips to nothing);
   --  Label_Truncated flags whether the caller's fitting shortened it. The
   --  label box (Label_X, Label_Y, Label_Width, Label_Height) is clipped to the
   --  window and the label dropped when it would be empty.
   --
   --  For a separator row (Is_Separator = True): a single one-pixel-tall
   --  divider rectangle at (Separator_X, Separator_Y, Separator_Width) is drawn
   --  and every command-row parameter is ignored.
   --
   --  The caller owns all policy: which command a row holds, its enabled/hover
   --  state, the highlight color choice, label localization and fitting, the
   --  row geometry, and the per-row hit and accessibility registration; the
   --  widget only emits the rectangle and text.
   --
   --  @param Rectangles Rectangle command vector for the highlight or divider.
   --  @param Text Text command vector for the label.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Row_X Command-row highlight left edge in pixels.
   --  @param Row_Y Command-row highlight top edge in pixels.
   --  @param Row_Width Command-row highlight width in pixels.
   --  @param Row_Height Command-row highlight height in pixels.
   --  @param Is_Separator When True, draw the divider instead of a command row.
   --  @param Separator_X Divider left edge in pixels.
   --  @param Separator_Y Divider top edge in pixels.
   --  @param Separator_Width Divider width in pixels.
   --  @param Highlight When True, paint the row highlight rectangle.
   --  @param Label_X Label box left edge in pixels.
   --  @param Label_Y Label box top edge in pixels.
   --  @param Label_Width Label box width in pixels.
   --  @param Label_Height Label box height in pixels.
   --  @param Label_Text Fitted label text; empty draws no label.
   --  @param Label_Truncated Whether the caller's fitting truncated the label.
   --  @param Shortcut_X Left edge of the command's keyboard shortcut, which
   --  shares the label's line (Label_Y, Label_Height); the caller places it at
   --  the row's far side and keeps the label's box clear of it.
   --  @param Shortcut_Width Shortcut box width in pixels.
   --  @param Shortcut_Text The shortcut as shown; empty draws none.
   --  @param Pressed Whether the highlighted row is held down.
   --  @param Enabled False greys the label and the shortcut.
   procedure Draw_Menu_Row
     (Rectangles      : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text            : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width      : Natural;
      Clip_Height     : Natural;
      Row_X           : Natural;
      Row_Y           : Natural;
      Row_Width       : Natural;
      Row_Height      : Natural;
      Is_Separator    : Boolean;
      Separator_X     : Natural;
      Separator_Y     : Natural;
      Separator_Width : Natural;
      Highlight       : Boolean;
      Label_X         : Natural;
      Label_Y         : Natural;
      Label_Width     : Natural;
      Label_Height    : Natural;
      Label_Text      : Guikit.Draw.UString;
      Label_Truncated : Boolean;
      Shortcut_X      : Natural := 0;
      Shortcut_Width  : Natural := 0;
      Shortcut_Text   : Guikit.Draw.UString := Ada.Strings.Unbounded.Null_Unbounded_String;
      Pressed         : Boolean := False;
      Enabled         : Boolean := True);

   --  Draw one command-palette (searchable-list) result row: the row background,
   --  a left selection accent bar when Selected, and up to three pre-fitted text
   --  runs -- the label, an optional right-aligned shortcut sharing the label's
   --  line (its top and height are Label_Y and Label_Height), and an optional
   --  description on a second line at the label's left edge (Label_X). Each text
   --  run is dropped when its box clips to nothing or its text is empty. The
   --  caller owns the geometry, the state-to-colour choice, the label fitting,
   --  and the hit / accessibility registration; the widget only emits the
   --  rectangles and text.
   --
   --  @param Rectangles Rectangle command vector for the background and accent.
   --  @param Text Text command vector for the label, shortcut and description.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Row_X Row left edge in pixels.
   --  @param Row_Y Row top edge in pixels.
   --  @param Row_Width Row width in pixels.
   --  @param Row_Height Row height in pixels.
   --  @param Background_Color Row background fill colour.
   --  @param Selected When True, paint the left selection accent bar.
   --  @param Accent_Color Selection accent bar colour.
   --  @param Label_X Label box left edge (also the description's left edge).
   --  @param Label_Y Label box top edge (also the shortcut's top edge).
   --  @param Label_Width Label box width in pixels.
   --  @param Label_Height Label box height (also the shortcut's height).
   --  @param Label_Text Fitted label text; empty draws no label.
   --  @param Label_Truncated Whether the caller's fitting shortened the label.
   --  @param Label_Color Label text colour.
   --  @param Shortcut_X Shortcut box left edge in pixels.
   --  @param Shortcut_Width Shortcut box width; zero draws no shortcut.
   --  @param Shortcut_Text Fitted shortcut text.
   --  @param Shortcut_Truncated Whether the caller's fitting shortened it.
   --  @param Shortcut_Color Shortcut text colour.
   --  @param Description_Y Description box top edge in pixels.
   --  @param Description_Width Description box width; zero draws no description.
   --  @param Description_Height Description box height in pixels.
   --  @param Description_Text Fitted description text.
   --  @param Description_Truncated Whether the caller's fitting shortened it.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   procedure Draw_Palette_Row
     (Rectangles            : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text                  : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width            : Natural;
      Clip_Height           : Natural;
      Row_X                 : Natural;
      Row_Y                 : Natural;
      Row_Width             : Natural;
      Row_Height            : Natural;
      Background_Color      : Guikit.Draw.Render_Color;
      Selected              : Boolean;
      Accent_Color          : Guikit.Draw.Render_Color;
      Label_X               : Natural;
      Label_Y               : Natural;
      Label_Width           : Natural;
      Label_Height          : Natural;
      Label_Text            : Guikit.Draw.UString;
      Label_Truncated       : Boolean;
      Label_Color           : Guikit.Draw.Render_Color;
      Shortcut_X            : Natural;
      Shortcut_Width        : Natural;
      Shortcut_Text         : Guikit.Draw.UString;
      Shortcut_Truncated    : Boolean;
      Shortcut_Color        : Guikit.Draw.Render_Color;
      Description_Y         : Natural;
      Description_Width     : Natural;
      Description_Height    : Natural;
      Description_Text      : Guikit.Draw.UString;
      Description_Truncated : Boolean;
      Line_Height           : Positive);

   --  Draw a boolean toggle switch: a filled track (On_Color when set, else
   --  Off_Color) with a one-pixel border and a square knob pushed to the right
   --  when On and to the left when Off. The caller owns the geometry, the
   --  colours, and the hit / accessibility registration; the widget only emits
   --  the rectangles.
   --
   --  @param Rectangles Rectangle command vector for the track, border and knob.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Track left edge in pixels.
   --  @param Y Track top edge in pixels.
   --  @param Width Track width in pixels.
   --  @param Height Track height in pixels.
   --  @param Is_On Whether the toggle is set.
   procedure Draw_Toggle
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Is_On       : Boolean);

   --  Draw a number stepper: a value box flanked by a decrement and an increment
   --  button. Each is a filled box with a one-pixel border and a padded, single-
   --  line label -- the current value, and the decrement/increment glyphs. All
   --  three boxes share Box_Y/Box_Height and all three labels share Text_Y/
   --  Text_Height (the label may sit lower than the box top). Labels are assumed
   --  to fit their boxes; the caller owns the geometry, colours and the hit /
   --  accessibility registration; the widget only emits the rectangles and text.
   --
   --  @param Rectangles Rectangle command vector for the three boxes.
   --  @param Text Text command vector for the value and glyph labels.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Box_Y Top edge of all three boxes in pixels.
   --  @param Box_Height Height of all three boxes in pixels.
   --  @param Text_Y Top edge of the labels in pixels.
   --  @param Text_Height Height of the label boxes in pixels.
   --  @param Value_X Value box left edge in pixels.
   --  @param Value_Width Value box width in pixels.
   --  @param Value_Text Current value label.
   --  @param Down_X Decrement button left edge in pixels.
   --  @param Up_X Increment button left edge in pixels.
   --  @param Button_Width Width of each stepper button in pixels.
   --  @param Decrement_Label Decrement glyph (e.g. "-").
   --  @param Increment_Label Increment glyph (e.g. "+").
   procedure Draw_Number_Stepper
     (Rectangles      : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text            : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width      : Natural;
      Clip_Height     : Natural;
      Box_Y           : Natural;
      Box_Height      : Natural;
      Text_Y          : Natural;
      Text_Height     : Natural;
      Value_X         : Natural;
      Value_Width     : Natural;
      Value_Text      : Guikit.Draw.UString;
      Down_X          : Natural;
      Up_X            : Natural;
      Button_Width    : Natural;
      Decrement_Label : Guikit.Draw.UString;
      Increment_Label : Guikit.Draw.UString);

   --  Draw the standard text button. It looks the same wherever it stands: it
   --  takes its size (Guikit.Layout.Button_Width and Button_Height), its room
   --  around the label and its colours from here, and a caller passes only
   --  where it stands, what it says and what state it is in. The caller also
   --  owns the hit test and the accessibility node, by the same size.
   --
   --  Given less room than its size it is drawn as large as the room, the
   --  label ending in an ellipsis; nothing is drawn without room.
   --
   --  @param Rectangles Rectangle command vector for the fill and border.
   --  @param Text Text command vector for the label.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Button left edge in pixels.
   --  @param Y Button top edge in pixels.
   --  @param Room_Width The most it may take across.
   --  @param Room_Height The most it may take down.
   --  @param Label The localized label.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @param Hovered Whether the pointer is over it.
   --  @param Pressed Whether the pointer holds it down.
   --  @param On Whether what it switches is on.
   --  @param Enabled Whether it answers; a disabled one shows no pointer.
   procedure Draw_Button
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Room_Width  : Natural;
      Room_Height : Natural;
      Label       : Guikit.Draw.UString;
      Line_Height : Positive;
      Hovered     : Boolean := False;
      Pressed     : Boolean := False;
      On          : Boolean := False;
      Enabled     : Boolean := True);

   --  Draw the box of a toolbar's glyph button: a fill and a border while it
   --  is pressed, on or pointed at, nothing otherwise. The caller draws the
   --  glyph over it (Guikit.Glyph_Icons.Draw, in Area's square), in
   --  Text_Color, or Disabled_Text_Color when the button cannot be used.
   --
   --  @param Rectangles Rectangle command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Area The button's parts (Guikit.Layout.Toolbar_Button_Area_Of).
   --  @param Hovered Whether the pointer is over it.
   --  @param Pressed Whether the pointer holds it down.
   --  @param On Whether what it switches is on.
   procedure Draw_Toolbar_Button
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Area        : Guikit.Layout.Toolbar_Button_Area;
      Hovered     : Boolean := False;
      Pressed     : Boolean := False;
      On          : Boolean := False);

   --  Draw the divider between two groups of a toolbar's buttons.
   --
   --  @param Rectangles Rectangle command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Where the later group begins.
   --  @param Bar_Y The toolbar's top edge in pixels.
   --  @param Bar_Height The toolbar's height in pixels.
   procedure Draw_Toolbar_Divider
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Bar_Y       : Natural;
      Bar_Height  : Natural);

   --  Mark a match of a search behind its text; the one the search is at is
   --  framed as well.
   --
   --  @param Rectangles Rectangle command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X The match's left edge in pixels.
   --  @param Y Its row's top edge in pixels.
   --  @param Width The match's width in pixels.
   --  @param Current Whether the search is at it.
   --  @param Line_Height The row's height in framebuffer pixels.
   procedure Draw_Match
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Current     : Boolean;
      Line_Height : Positive);

   --  Draw the caret of a text field, as tall as the font and level with its
   --  letters.
   --
   --  @param Rectangles Rectangle command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X The field's left edge in pixels.
   --  @param Y The field's top edge in pixels.
   --  @param Width The field's width in pixels.
   --  @param Height The field's height in pixels.
   --  @param Caret_X Where the caret stands; kept inside the field.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   procedure Draw_Field_Caret
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Caret_X     : Natural;
      Line_Height : Positive);

   --  Draw a text field's state over its box (Draw_Input_Field): its border
   --  while it is focused, invalid, pointed at or pressed, and while it is
   --  focused the focus ring and the caret.
   --
   --  @param Rectangles Rectangle command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X The field's left edge in pixels.
   --  @param Y The field's top edge in pixels.
   --  @param Width The field's width in pixels.
   --  @param Height The field's height in pixels.
   --  @param Caret_X Where the caret stands.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @param Focused Whether it has the keyboard.
   --  @param Hovered Whether the pointer is over it.
   --  @param Pressed Whether the pointer holds it down.
   --  @param Valid Whether its text can be used.
   procedure Draw_Field_State
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Caret_X     : Natural;
      Line_Height : Positive;
      Focused     : Boolean := False;
      Hovered     : Boolean := False;
      Pressed     : Boolean := False;
      Valid       : Boolean := True);

   --  Draw a toolbar's search field whole: its box, what is typed or the
   --  placeholder, at its end the count of matches while something is
   --  typed, and its state.
   --
   --  @param Rectangles Rectangle command vector to append to.
   --  @param Text Text command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X The field's left edge in pixels.
   --  @param Y The field's top edge in pixels.
   --  @param Width The field's width in pixels.
   --  @param Height The field's height in pixels.
   --  @param Text_X Where what is typed begins.
   --  @param Text_Width The room it has.
   --  @param Count_Width The room after that for the count.
   --  @param Content What is typed.
   --  @param Cursor Zero-based byte offset of the caret in Content.
   --  @param Placeholder What the empty field says.
   --  @param Count The count of matches.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @param Focused Whether it has the keyboard.
   --  @param Hovered Whether the pointer is over it.
   --  @param Pressed Whether the pointer holds it down.
   --  @param Selected_From Zero-based byte offset where the selected text
   --    begins; drawn while the field has the keyboard.
   --  @param Selected_To Just past its end; Selected_From when none is.
   --  @param Found False when nothing matches what is typed: it and the count
   --    are in the error colour.
   procedure Draw_Search_Field
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Text_X      : Natural;
      Text_Width  : Natural;
      Count_Width : Natural;
      Content     : String;
      Cursor      : Natural;
      Placeholder : String;
      Count       : String;
      Line_Height : Positive;
      Focused     : Boolean := False;
      Hovered     : Boolean := False;
      Pressed     : Boolean := False;
      Selected_From : Natural := 0;
      Selected_To   : Natural := 0;
      Found         : Boolean := True);

   --  Draw a hover tooltip beside the pointer: right of it if it fits inside
   --  the frame's margin, else left of it, else clamped to the frame; below
   --  it if it fits, else above it, else clamped likewise. It covers what is
   --  under it only as a level of its own, drawn over the frame.
   --
   --  @param Rectangles Rectangle command vector to append to.
   --  @param Text Text command vector to append to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Pointer_X The pointer's X in pixels.
   --  @param Pointer_Y The pointer's Y in pixels.
   --  @param Label What it says, its rows parted by line feeds.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   procedure Draw_Hover_Tooltip
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Pointer_X   : Natural;
      Pointer_Y   : Natural;
      Label       : String;
      Line_Height : Positive);

   --  Draw a floating hover tooltip's box with no label: the fill and the
   --  four border edges Draw_Tooltip emits, after removing the queued text
   --  the box covers. A caller laying its own rows of text inside appends
   --  them after this.
   --
   --  @param Rectangles Rectangle command vector for the fill and border.
   --  @param Text Text command vector; text under the box is removed.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Box_X Tooltip box left edge in pixels.
   --  @param Box_Y Tooltip box top edge in pixels.
   --  @param Box_Width Tooltip box width in pixels.
   --  @param Box_Height Tooltip box height in pixels.
   procedure Draw_Tooltip_Box
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text        : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Box_X       : Natural;
      Box_Y       : Natural;
      Box_Width   : Natural;
      Box_Height  : Natural);

   --  Draw a floating hover tooltip: a filled box with a one-pixel border and a
   --  single padded text label. The rectangles are emitted as the fill followed
   --  by the top, left, bottom and right border edges in that order, then the
   --  label. Label_Text is the already localized and fitted label (empty draws
   --  no label, e.g. when it clips to nothing); Label_Truncated flags whether
   --  the caller's fitting shortened it. The label box (Label_X, Label_Y,
   --  Label_Width, Label_Height) is clipped to the window and the label dropped
   --  when it would be empty. A drop shadow, if any, is a separate
   --  Draw_Drop_Shadow call in the caller. The caller owns all policy: hover
   --  detection, the tooltip text and which element it is for, the box geometry
   --  and placement, the colors, the label localization and fitting, and any
   --  hit-region or accessibility bookkeeping; the widget only emits the box and
   --  label.
   --
   --  @param Rectangles Rectangle command vector for the fill and border.
   --  @param Text Text command vector for the label.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Box_X Tooltip box left edge in pixels.
   --  @param Box_Y Tooltip box top edge in pixels.
   --  @param Box_Width Tooltip box width in pixels.
   --  @param Box_Height Tooltip box height in pixels.
   --  @param Label_X Label box left edge in pixels.
   --  @param Label_Y Label box top edge in pixels.
   --  @param Label_Width Label box width in pixels.
   --  @param Label_Height Label box height in pixels.
   --  @param Label_Text Fitted label text; empty draws no label.
   --  @param Label_Truncated Whether the caller's fitting truncated the label.
   procedure Draw_Tooltip
     (Rectangles      : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text            : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Clip_Width      : Natural;
      Clip_Height     : Natural;
      Box_X           : Natural;
      Box_Y           : Natural;
      Box_Width       : Natural;
      Box_Height      : Natural;
      Label_X         : Natural;
      Label_Y         : Natural;
      Label_Width     : Natural;
      Label_Height    : Natural;
      Label_Text      : Guikit.Draw.UString;
      Label_Truncated : Boolean);

   --  Draw a text insertion caret: a single filled vertical rectangle, clipped
   --  to the window and dropped when it would be empty. The caller owns all
   --  policy -- it computes the caret's x from the cursor position and the
   --  glyph advance, its height and vertical centering from the font, decides
   --  which input field is active, and whether the caret is currently visible
   --  (blink phase); the widget only emits the one rectangle.
   --
   --  @param Rectangles Rectangle command vector to append the caret to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Caret left edge in pixels.
   --  @param Y Caret top edge in pixels.
   --  @param Height Caret height in pixels; nothing is drawn when zero.
   --  @param Line_Height The line height in use, which its width follows.
   procedure Draw_Caret
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Height      : Natural;
      Line_Height : Positive);

   --  Draw the highlight behind selected text in a field.
   --
   --  @param Rectangles Rectangle command vector to append the highlight to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Left edge of the selected text in pixels.
   --  @param Y Top edge in pixels.
   --  @param Width Width of the selected text in pixels.
   --  @param Height Height in pixels.
   procedure Draw_Text_Selection
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural);

   --  Draw the highlight behind the selected text of a single-line field, as
   --  the field is scrolled: between where the caret would stand at each end.
   --  Nothing is drawn when From and To are the same.
   --
   --  @param Rectangles Rectangle command vector to append the highlight to.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Left edge of the field's text in pixels.
   --  @param Y Top edge of the field's text in pixels.
   --  @param Width The room the text has in pixels.
   --  @param Height Height of the highlight in pixels.
   --  @param Content The field's whole text (UTF-8).
   --  @param From Zero-based byte offset of the selection's start.
   --  @param To Zero-based byte offset just past its end.
   --  @param Skip_Bytes Leading bytes scrolled off (Guikit.Text_Fields.View).
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @param Has_Glyph Whether the font can draw a code point, as for
   --    Guikit.Text_Fields.Caret_X.
   procedure Draw_Field_Selection
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural;
      Content     : String;
      From        : Natural;
      To          : Natural;
      Skip_Bytes  : Natural;
      Line_Height : Positive;
      Has_Glyph   : access function (Codepoint : Natural) return Boolean := null);

   --  Draw a rubber-band (marquee) selection rectangle: a translucent fill
   --  followed by a one-pixel border around the same box, in that order. The
   --  caller owns all policy -- it computes the drag-region geometry from the
   --  drag anchor and the pointer, resolves the fill and border colors, and
   --  decides when a drag is in progress; the widget only emits the fill and
   --  border rectangles.
   --
   --  @param Rectangles Rectangle command vector for the fill and border.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param X Marquee left edge in pixels.
   --  @param Y Marquee top edge in pixels.
   --  @param Width Marquee width in pixels; nothing is drawn when zero.
   --  @param Height Marquee height in pixels; nothing is drawn when zero.
   procedure Draw_Marquee
     (Rectangles  : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      X           : Natural;
      Y           : Natural;
      Width       : Natural;
      Height      : Natural);

   --  Cut what was drawn last off at a frame row: the commands from the
   --  given positions on, of a list's row that is only partly in view above
   --  a bar. A rectangle is shortened, text and icons are marked to be cut
   --  when drawn (Clip_Bottom), and what starts at or below the row is
   --  removed.
   --
   --  @param Rectangles Rectangle commands; those from First_Rectangle are cut.
   --  @param Text_Commands Text commands; those from First_Text are cut.
   --  @param Icons Icon commands; those from First_Icon are cut.
   --  @param First_Rectangle Position of the first rectangle to cut.
   --  @param First_Text Position of the first text command to cut.
   --  @param First_Icon Position of the first icon to cut.
   --  @param Bottom The frame row nothing of them is drawn at or below.
   procedure Cut_Below
     (Rectangles      : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text_Commands   : in out Guikit.Draw.Text_Command_Vectors.Vector;
      Icons           : in out Guikit.Draw.Icon_Command_Vectors.Vector;
      First_Rectangle : Positive;
      First_Text      : Positive;
      First_Icon      : Positive;
      Bottom          : Natural);

end Guikit.Widgets;
