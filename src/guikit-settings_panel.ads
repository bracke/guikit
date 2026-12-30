with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.Dropdown;
with Guikit.Input;
with Guikit.Scroll_Bars;
with Guikit.Text_Fields;

package Guikit.Settings_Panel is
   --  A stateful, scrollable settings/preferences form built on top of the pure
   --  guikit widget tier. The caller supplies a list of typed field descriptors
   --  (each: a label, a kind, a current value, and -- where it makes sense -- the
   --  set of allowed values); the component renders the matching widget per field
   --  (toggle, segmented choice, dropdown, number stepper, text field, button row), owns the
   --  focus/scroll/hit-testing, and reports a single change back to the caller when
   --  the user edits a field or presses a button. The caller decides what a change
   --  means (validate it, apply it to its own model, persist it) and re-supplies
   --  the fields.
   --
   --  This is a higher, *stateful* tier than Guikit.Widgets -- the widgets stay
   --  pure; this bundles them for the common "edit a set of typed settings" case,
   --  the sibling of Guikit.Command_Palette.

   --  Variable-length UTF-8 text retained by the control.
   subtype UString is Ada.Strings.Unbounded.Unbounded_String;

   --  Reuse dropdown label storage for both option captions and their stored values.
   package UString_Vectors renames Guikit.Dropdown.Label_Vectors;

   --  The kind of a form row, which selects the widget and interaction.
   type Field_Kind is
     (Section,   --  a non-interactive section header (Label only)
      Toggle,    --  a boolean; Value is "true" / "false"
      Choice,    --  pick one of Option_Values; Value is the chosen token
      Number,    --  an integer clamped to [Min .. Max]; Value is the number text
      Text,      --  a free-text value; the caller edits the whole string
      Shortcut,  --  a keyboard chord captured press-to-capture; Value is the chord text
      Buttons,   --  a row of buttons; Option_Values are ids, Option_Labels labels
      Dropdown); --  a Choice among many: a box that opens a list of the options

   --  One row of the form. Key is opaque to the panel and echoed back on a
   --  change so the caller can map it to its own setting. For Choice, Dropdown and Buttons,
   --  Option_Values holds the tokens/ids and Option_Labels their display labels
   --  (parallel vectors). Number uses Min/Max. Help is shown under the row while
   --  it is focused.
   --
   --  @field Key Application key echoed on change.
   --  @field Label Caption beside the control.
   --  @field Kind Editor or action to display.
   --  @field Value Stored text or selected option token.
   --  @field Option_Values Choice tokens or action identifiers.
   --  @field Option_Labels Captions parallel to Option_Values.
   --  @field Option_Icons Buttons: a glyph for each button (see Glyph_Kind).
   --  @field Min Inclusive lower bound for numbers.
   --  @field Max Inclusive upper bound for numbers.
   --  @field Enabled Whether the field accepts user interaction.
   --  @field Help Guidance shown while focused.
   type Field is record
      Key           : UString;
      Label         : UString;
      Kind          : Field_Kind := Section;
      Value         : UString;
      Option_Values : UString_Vectors.Vector;
      Option_Labels : UString_Vectors.Vector;
      --  A row of Buttons with as many glyphs' identifiers here as it has
      --  buttons (Guikit.Glyph_Icons.Id) is drawn as a toolbar's buttons are:
      --  each a glyph (Placed_Glyphs), with its label as the tooltip.
      Option_Icons  : UString_Vectors.Vector;
      Min           : Integer := 0;
      Max           : Integer := 0;
      Enabled       : Boolean := True;
      Help          : UString;
      --  Shortcut: how Value reads to a person (localized modifier names, say),
      --  shown in its place when not empty. Value stays what is reported back.
      Display       : UString;
   end record;

   --  Settings rows in form order, including section headings.
   package Field_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Field);

   --  Presentation settings for the panel and its surrounding window.
   --
   --  @field Line_Height Height of one text line in pixels.
   type Configuration is record
      Line_Height     : Positive := 20;
      Title           : UString;             --  panel heading
      Status          : UString;             --  a status/validation line at the foot
      Status_Is_Error : Boolean := False;    --  colour the status line as an error
      --  Hover tooltip shown over the section-tab switcher (empty for none). The
      --  caller supplies the localized text; the panel keeps no domain wording.
      Switch_Tooltip  : UString;
      --  The close button's accessible name; the caller supplies the localized
      --  word.
      Close_Label     : UString := Ada.Strings.Unbounded.To_Unbounded_String ("Close");
      --  True when the panel is all of a window that titles and closes it:
      --  it draws no heading row and no close button, and its tabs start
      --  at the top. The heading still names the panel to a screen reader.
      Bare            : Boolean := False;
   end record;

   --  Focus, active section, edits and pending changes for one settings form.
   type Panel is private;

   --  Replace the presentation configuration.
   --
   --  @param P Panel to update.
   --  @param Config New configuration.
   procedure Set_Configuration (P : in out Panel; Config : Configuration);

   --  Replace the field list (keeping the focused row and scroll where possible).
   --
   --  @param P Panel to update.
   --  @param Fields New field list.
   procedure Set_Fields (P : in out Panel; Fields : Field_Vectors.Vector);

   --  Clear the focus, scroll and any pending change (e.g. when opening).
   --
   --  @param P Panel to update.
   procedure Reset (P : in out Panel);

   --  The Section fields act as tabs: the panel shows a segmented switcher of the
   --  section labels and renders only the active section's fields (plus any
   --  fields that precede the first Section, which stay always visible).

   --  How many Section fields there are (the number of tabs).
   --
   --  @param P Panel to query.
   --  @return The number of Section fields.
   function Section_Count (P : Panel) return Natural;

   --  The one-based ordinal of the currently shown section.
   --
   --  @param P Panel to query.
   --  @return The one-based ordinal of the active section.
   function Active_Section (P : Panel) return Natural;

   --  Show the Ordinal-th section (clamped to 1 .. Section_Count), moving focus
   --  to its first focusable field and resetting the scroll.
   --
   --  @param P Panel to update.
   --  @param Ordinal One-based ordinal of the section to show.
   procedure Set_Active_Section (P : in out Panel; Ordinal : Natural);

   --  Move keyboard focus by Delta_Rows over the focusable (non-Section) fields,
   --  clamped. Produces no change.
   --
   --  @param P Panel to update.
   --  @param Delta_Rows Number of focusable fields to move by (negative moves up).
   procedure Move_Focus (P : in out Panel; Delta_Rows : Integer);

   --  Advance/retreat the focused Toggle, Choice or Dropdown to the next/previous value,
   --  or step a focused Number. Emits Value_Changed. On a focused Buttons row,
   --  highlight the next/previous button instead, wrapping, and emit nothing.
   --
   --  @param P Panel to update.
   --  @param Forward True for the next value, False for the previous one.
   procedure Cycle_Choice (P : in out Panel; Forward : Boolean);

   --  Press the focused Buttons row's highlighted button (Focused_Button), as
   --  a click on it does: emits Button_Pressed. Nothing happens when the
   --  focused field is no Buttons row or is disabled.
   --
   --  @param P Panel to update.
   procedure Press_Focused_Button (P : in out Panel);

   --  Step the focused Number up or down by one, clamped to [Min .. Max]. Emits
   --  Value_Changed when the value changes.
   --
   --  @param P Panel to update.
   --  @param Up True to increment, False to decrement.
   procedure Step_Number (P : in out Panel; Up : Boolean);

   --  Replace the whole value of the focused Text field (the caller does the text
   --  editing). Emits Value_Changed. A no-op unless a Text field is focused.
   --
   --  @param P Panel to update.
   --  @param Text New value for the focused Text field.
   procedure Set_Focused_Value (P : in out Panel; Text : String);

   --  The caret of the focused Text field: a byte offset into its value, at a
   --  character boundary. A field gets the caret at its end when it takes the
   --  focus; the caller moves it (Set_Focused_Caret) as it edits, and the
   --  frame draws it there, scrolling a long value to keep it in view.
   --
   --  @param P Panel to query.
   --  @return The caret's byte offset, 0 .. the value's length (0 when no
   --    Text field is focused).
   function Focused_Caret (P : Panel) return Natural;

   --  Put the focused Text field's caret at Position, moved back to the
   --  character boundary at or before it and clamped to the value. A no-op
   --  unless a Text field is focused. Produces no change.
   --
   --  @param P Panel to update.
   --  @param Position Byte offset into the focused value.
   procedure Set_Focused_Caret (P : in out Panel; Position : Natural);

   --  The focused Text field: its value, its caret and what is selected.
   --
   --  @param P Panel to query.
   --  @return The field, empty when no Text field is focused.
   function Focused_Text_Field (P : Panel) return Guikit.Text_Fields.Field_State;

   --  Put the focused Text field's caret at Cursor and select what is between
   --  it and Anchor, nothing when they are the same. A no-op unless a Text
   --  field is focused.
   --
   --  @param P Panel to update.
   --  @param Cursor Byte offset into the focused value, clamped to a
   --    character's start.
   --  @param Anchor Where the selection began, likewise.
   procedure Select_Focused_Text (P : in out Panel; Cursor : Natural; Anchor : Natural);

   --  Where the last frame drew the focused Text field's value, for a press
   --  or a drag in it.
   --
   --  @param P Panel to query.
   --  @return The field, of no width when no Text field is focused or it was
   --    not drawn.
   function Drawn_Text (P : Panel) return Guikit.Text_Fields.Drawn_Field;

   --  A glyph button's glyph, where the last frame has it.
   --
   --  @field Id The glyph's identifier (Guikit.Glyph_Icons.Id).
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Size Side of its square in pixels.
   --  @field Enabled Whether its button can be pressed.
   type Placed_Glyph is record
      Id      : UString;
      X, Y    : Natural := 0;
      Size    : Natural := 0;
      Enabled : Boolean := True;
   end record;

   --  Glyphs in the order drawn.
   package Placed_Glyph_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => Placed_Glyph);

   --  The glyphs of the last frame's glyph buttons, which the application
   --  draws over the panel in its text colour (the disabled one for a button
   --  that is not enabled): a panel drawn over other content has no triangles.
   --  One under a tooltip or an open list is left out.
   --
   --  @param P Panel to query.
   --  @return The glyphs.
   function Placed_Glyphs (P : Panel) return Placed_Glyph_Vectors.Vector;

   --  Press-to-capture for Shortcut fields. Clicking a Shortcut row arms it; the
   --  panel then reports Is_Capturing so the caller can route the next physical
   --  chord to the panel instead of acting on it. The caller formats the chord to
   --  text (the panel is domain-free) and commits it with Set_Captured_Shortcut,
   --  or cancels with Cancel_Capture. Passing an empty Text records an unbind.

   --  Arm the currently-focused field for capture when it is an enabled Shortcut
   --  field (the keyboard-activation path, e.g. Enter on a focused Shortcut row;
   --  clicking the row arms it too). A no-op otherwise.
   --
   --  @param P Panel to update.
   procedure Begin_Capture (P : in out Panel);

   --  Whether a Shortcut field is currently armed for capture.
   --
   --  @param P Panel to query.
   --  @return True when a Shortcut field is armed.
   function Is_Capturing (P : Panel) return Boolean;

   --  The Key of the armed Shortcut field, or an empty string when none is armed.
   --
   --  @param P Panel to query.
   --  @return The armed field's Key, or "" when none is armed.
   function Capturing_Key (P : Panel) return String;

   --  Commit a captured chord to the armed Shortcut field: set its Value to Text
   --  (empty for an unbind), disarm, and emit Value_Changed. A no-op when no
   --  field is armed.
   --
   --  @param P Panel to update.
   --  @param Text Captured chord text (empty for an unbind).
   procedure Set_Captured_Shortcut (P : in out Panel; Text : String);

   --  Disarm capture without changing any field (e.g. on Escape). Produces no
   --  change.
   --
   --  @param P Panel to update.
   procedure Cancel_Capture (P : in out Panel);

   --  The focused Dropdown's list. While it is open the panel's wheel, clicks
   --  and typed text (Type_Text) are the list's, a click outside it only
   --  closing it; anything that moves the focus closes it. The value changes
   --  when an option is chosen, not as the highlight moves.

   --  Whether a Dropdown's list is open.
   --
   --  @param P Panel to query.
   --  @return True while one is.
   function List_Is_Open (P : Panel) return Boolean;

   --  Close the open list without a choice, if one is open.
   --
   --  @param P Panel to update.
   procedure Close_List (P : in out Panel);

   --  Offer a key to the focused Dropdown: Enter, Space and Alt+Down open its
   --  list, and the open list takes the keys Guikit.Dropdown.Handle_Key names,
   --  Escape among them. Handle_Key asks this first; a caller that acts on
   --  Escape, or handles keys itself, asks it before.
   --
   --  @param P Panel the key is for.
   --  @param Key The key pressed.
   --  @param Modifiers The modifiers held.
   --  @return True when the Dropdown took the key; a choice leaves its change
   --    for Take_Change.
   function Handle_List_Key
     (P         : in out Panel;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set) return Boolean;

   --  Typed text: with a list open, highlight the next option that begins
   --  with it. Otherwise nothing changes.
   --
   --  @param P Panel to update.
   --  @param Text What was typed, UTF-8.
   procedure Type_Text (P : in out Panel; Text : String);

   --  Scroll the content by whole rows (positive scrolls down), or the open
   --  list when there is one.
   --
   --  @param P Panel to update.
   --  @param Lines Number of rows to scroll (positive scrolls down).
   procedure Scroll (P : in out Panel; Lines : Integer);

   --  How far the content is scrolled, or the open list when there is one.
   --
   --  @param P Panel to inspect.
   --  @return The scroll offset in rows; 0 at the top.
   function Scroll_Offset (P : Panel) return Natural;

   --  Offer the scrollbar a press: on its thumb it takes hold of it for
   --  Drag_Scrollbar, beside the thumb it turns a page.  An open list
   --  has the press and the drag instead.
   --
   --  @param P The panel.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @param Taken Whether the press was on the bar, and is nothing else's.
   procedure Press_Scrollbar (P : in out Panel; X, Y : Integer; Taken : out Boolean);

   --  Have the thumb held since such a press follow the pointer.
   --
   --  @param P The panel.
   --  @param Y Pointer Y in pixels.
   procedure Drag_Scrollbar (P : in out Panel; Y : Integer);

   --  Hit-test a window coordinate using the most recent render: focus a row,
   --  flip a toggle, pick a choice cell, step a number, or press a button. Emits
   --  the corresponding change.
   --
   --  @param P Panel to update.
   --  @param X Window X coordinate in pixels.
   --  @param Y Window Y coordinate in pixels.
   --  @return True when a hit landed on the panel (focus and/or a change).
   function Click (P : in out Panel; X : Integer; Y : Integer) return Boolean;

   --  The keys every settings form takes alike: Up and Down, and Tab and
   --  Shift+Tab, move between fields; Ctrl+Tab and Ctrl+Shift+Tab move
   --  between sections; Left, Right and Space step the focused toggle or
   --  choice. On a Buttons row Left and Right move between its buttons and
   --  Enter or Space presses the highlighted one, as a dialog's buttons
   --  answer. A Dropdown's list has its keys first (Handle_List_Key). A step
   --  or press leaves its change for Take_Change.
   --
   --  @param P Panel the key is for.
   --  @param Key The key pressed.
   --  @param Modifiers The modifiers held.
   --  @return True when the key was the panel's.
   function Handle_Key
     (P         : in out Panel;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set) return Boolean;

   --  The kind of the focused field (Section when none).
   --
   --  @param P Panel to query.
   --  @return The focused field's kind, or Section when none is focused.
   function Focused_Kind (P : Panel) return Field_Kind;

   --  The highlighted button of the focused Buttons row: the first until
   --  Left or Right moves it, or a click presses another.
   --
   --  @param P Panel to query.
   --  @return The button's 1-based place in the row, or 0 when the focused
   --  field is no Buttons row.
   function Focused_Button (P : Panel) return Natural;

   --  The key of the focused field ("" when none).
   --
   --  @param P Panel to query.
   --  @return The focused field's Key, or "" when none is focused.
   function Focused_Key (P : Panel) return String;

   --  The value of the focused field ("" when none).
   --
   --  @param P Panel to query.
   --  @return The focused field's Value, or "" when none is focused.
   function Focused_Value (P : Panel) return String;

   --  The change produced by the most recent input, if any. A change kind of
   --  Value_Changed carries the field Key and its new Value; Button_Pressed
   --  carries the buttons-row Key and the pressed button's id in Value. Reading a
   --  change clears it.
   --
   --  @enum No_Change No pending event.
   --  @enum Value_Changed A setting acquired a new value.
   --  @enum Button_Pressed An action button was activated.
   type Change_Kind is (No_Change, Value_Changed, Button_Pressed);

   --  Event returned to the application after a field interaction.
   --
   --  @field Kind Event discriminator.
   --  @field Key Key of the affected field.
   --  @field Value New setting text or the activated button identifier.
   type Change is record
      Kind  : Change_Kind := No_Change;
      Key   : UString;
      Value : UString;
   end record;

   --  Return the change produced by the most recent input and clear it.
   --
   --  @param P Panel to read the pending change from.
   --  @return The pending change (Kind = No_Change when there is none).
   function Take_Change (P : in out Panel) return Change;

   --  Render the panel within a region and remember the row layout for Click.
   --
   --  Emits the panel (drop shadow, background, border, title, close button), a
   --  widget per field (toggle / segmented choice / dropdown / number stepper / text field /
   --  button row), section headers, the focused field's help and the status line,
   --  and the scrollbar, plus one accessibility node per element. The caller
   --  submits Rectangles/Text and owns the accessibility nodes.
   --
   --  @param P Panel to render (updates its cached row layout + scroll clamp).
   --  @param Region_X Left edge of the panel region in pixels.
   --  @param Region_Y Top edge of the panel region in pixels.
   --  @param Region_Width Panel region width in pixels.
   --  @param Region_Height Panel region height in pixels.
   --  @param Clip_Width Drawable window width in pixels.
   --  @param Clip_Height Drawable window height in pixels.
   --  @param Focused Whether the panel has keyboard focus.
   --  @param Hover_X Cursor X in pixels (negative when off-window).
   --  @param Hover_Y Cursor Y in pixels.
   --  @param Rectangles Out: rectangle commands; whatever the vectors held
   --  before is dropped, here and in the parameters below.
   --  @param Text Out: text commands.
   --  @param Accessibility Out: accessibility nodes.
   --  @param Has_Glyph Whether the fonts the text is drawn with draw a code
   --  point, so a field's caret stands where the drawn text has it
   --  (Guikit.Text_Fields); null asks Guikit.Bidi.Can_Draw_Form, which
   --  answers for the fonts Guikit.Text draws with.
   --  @param Tooltip_Ready Whether the pointer has rested long enough for a
   --  hover tooltip: False while it moves, so none flashes as it passes.
   procedure Build_Frame
     (P             : in out Panel;
      Region_X      : Natural;
      Region_Y      : Natural;
      Region_Width  : Natural;
      Region_Height : Natural;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Focused       : Boolean;
      Hover_X       : Integer;
      Hover_Y       : Integer;
      Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Has_Glyph     : access function (Codepoint : Natural) return Boolean := null;
      Tooltip_Ready : Boolean := True);

private

   --  What a cached hit rectangle does when clicked.
   type Hit_Kind is
     (Hit_Focus,        --  focus this field (Field_Index)
      Hit_Toggle,       --  flip the toggle (Field_Index)
      Hit_Choice,       --  pick option Option of a Choice (Field_Index)
      Hit_Step_Down,    --  decrement a Number (Field_Index)
      Hit_Step_Up,      --  increment a Number (Field_Index)
      Hit_Button,       --  press button Option of a Buttons row (Field_Index)
      Hit_Text,         --  put the caret in this Text field (Field_Index)
      Hit_Dropdown,     --  open the list of a Dropdown (Field_Index)
      Hit_Tab);         --  switch to section Option (the section-switcher cells)

   --  One clickable region of the most recently drawn form.
   --
   --  @field Kind Action associated with the region.
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field W Hit width in pixels.
   --  @field H Hit height in pixels.
   type Hit_Rect is record
      Kind        : Hit_Kind := Hit_Focus;
      Field_Index : Natural  := 0;   --  1-based index into Fields (0 for Hit_Close)
      Option      : Natural  := 0;   --  choice cell / button index (1-based)
      X, Y, W, H  : Natural  := 0;
   end record;

   --  Hit regions recorded by the last panel layout.
   package Hit_Rect_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Hit_Rect);

   --  State retained across settings frames.
   --
   --  @field Config Panel presentation options.
   --  @field Fields Current rows including section headers.
   --  @field Caret_Field Field owning the stored caret offset.
   --  @field Anchor Where the selection in Caret_Field began.
   --  @field Drawn_Field Field the last frame drew as edited, or zero.
   --  @field Scrolled How that field's value was scrolled.
   --  @field Glyphs The glyph buttons' glyphs of the last frame.
   --  @field Pending Change waiting for the application.
   --  @field Bar The rows' scrollbar as last drawn.
   --  @field Listed Index of the open dropdown or zero.
   --  @field Box_X Left edge of the dropdown anchor in pixels.
   --  @field Box_Y Top of the anchor in pixels.
   --  @field Box_W Anchor width in pixels.
   --  @field Box_H Anchor height in pixels.
   type Panel is record
      Config        : Configuration;
      Fields        : Field_Vectors.Vector;
      Focused       : Natural := 0;   --  1-based index into Fields, 0 = none
      Capturing     : Natural := 0;   --  1-based Shortcut field armed for capture, 0 = none
      Active        : Natural := 1;   --  1-based active section (tab) ordinal
      Offset        : Natural := 0;   --  scroll offset in rows
      --  The Buttons row (a 1-based index into Fields) whose highlighted
      --  button is Button, 0 for none. It holds only while that row has the
      --  focus, so moving the focus away and back starts at the first.
      Button_Field  : Natural := 0;
      --  The highlighted button of row Button_Field, 1-based.
      Button        : Positive := 1;
      --  The focus Build_Frame last scrolled into view (0 = none yet). The
      --  frame follows the focus only when it differs, so a wheel scroll away
      --  from an unchanged focus sticks; an edit resets it to re-follow.
      Followed      : Natural := 0;
      --  The caret of the Text field Caret_Field (a 1-based index into
      --  Fields), as a byte offset; any other focused field has its caret at
      --  the end of its value.
      Caret         : Natural := 0;
      Caret_Field   : Natural := 0;
      --  Where the selection in that field began, Caret for none.
      Anchor        : Natural := 0;
      --  How the last frame scrolled the Text field Drawn_Field, the one
      --  being edited; every other is drawn from its start.
      Drawn_Field   : Natural := 0;
      Scrolled      : Guikit.Text_Fields.View;
      Content_Rows  : Natural := 0;   --  total rows from the last render
      Visible_Rows  : Natural := 0;   --  visible rows from the last render
      Hits          : Hit_Rect_Vectors.Vector;   --  from the last Build_Frame
      Glyphs        : Placed_Glyph_Vectors.Vector;   --  from it, too
      Pending       : Change;
      Bar           : Guikit.Scroll_Bars.Bar;
      --  The open list, that of the Dropdown Listed (a 1-based index into
      --  Fields), and where the last frame drew that field's box.
      List          : Guikit.Dropdown.List_State;
      Listed        : Natural := 0;
      Box_X, Box_Y  : Natural := 0;
      Box_W, Box_H  : Natural := 0;
   end record;

end Guikit.Settings_Panel;
