with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.Dropdown;
with Guikit.Input;
with Guikit.Scroll_Bars;
with Guikit.Text_Fields;

package Guikit.Row_Form is
   --  A dialog of rows, each with several controls side by side: captions, boxes
   --  that open a list, text fields, buttons and lines of text with a part
   --  marked. The caller hands over the rows, draws the form, passes it keys,
   --  text and clicks, and takes back what the user changed; then it hands over
   --  the rows as they are after the change. The form keeps what is no value:
   --  which control has the keyboard, the caret, the open list, the scrolling.
   --
   --  Rows flagged At_End stand at the panel's foot whatever is scrolled above
   --  them, their controls at its right.
   --
   --  Task safety: a form is used by one task.

   --  Variable-length UTF-8 text.
   subtype UString is Ada.Strings.Unbounded.Unbounded_String;

   --  What a cell is.
   --
   --  @enum Caption Text.
   --  @enum Choice A box that opens a list of its options.
   --  @enum Entry_Field A text field.
   --  @enum Button A button.
   --  @enum Sample A line of text, a part of it marked.
   type Cell_Kind is (Caption, Choice, Entry_Field, Button, Sample);

   --  How a caption or a sample stands out.
   --
   --  @enum Plain As any text.
   --  @enum Muted Less than the rest.
   --  @enum Failed As an error.
   type Tone is (Plain, Muted, Failed);

   --  One control.
   --
   --  @field Key What the caller knows it by; "" for a caption.
   --  @field Name What a screen reader calls it; its Value when "".
   --  @field Kind What it is.
   --  @field Value Its text: a caption's, a field's, a button's label.
   --  @field Options What a Choice offers.
   --  @field Chosen Which of them is chosen.
   --  @field Columns Its width in characters; 0 for a button's or a box's own
   --    width, and for the room left in its row for any other.
   --  @field Fills A box takes the room left in its row, as a field does.
   --  @field Enabled Whether it answers.
   --  @field Look How a caption or a sample stands out.
   --  @field Mark_First First byte a Sample has marked, from 1.
   --  @field Mark_Last The last, less than Mark_First for none.
   type Cell is record
      Key        : UString;
      Name       : UString;
      Kind       : Cell_Kind := Caption;
      Value      : UString;
      Options    : Guikit.Dropdown.Label_Vectors.Vector;
      Chosen     : Natural := 0;
      Columns    : Natural := 0;
      Fills      : Boolean := False;
      Enabled    : Boolean := True;
      Look       : Tone := Plain;
      Mark_First : Positive := 1;
      Mark_Last  : Natural := 0;
   end record;

   --  A row's controls from left to right.
   package Cell_Vectors is new Ada.Containers.Vectors (Positive, Cell);

   --  One row.
   --
   --  @field Cells Its controls from left to right.
   --  @field Line_Above Whether a line parts it from the row before.
   --  @field At_End Whether it stands at the panel's foot.
   type Row is record
      Cells      : Cell_Vectors.Vector;
      Line_Above : Boolean := False;
      At_End     : Boolean := False;
   end record;

   --  The rows from top to bottom.
   package Row_Vectors is new Ada.Containers.Vectors (Positive, Row);

   --  A form and its state.
   type Form is private;

   --  Install the rows. The control with the keyboard keeps it where one of
   --  its key is still there, with its caret where its text is the same; else
   --  the first that takes the keyboard has it.
   --
   --  @param F The form.
   --  @param Rows The rows.
   procedure Set_Rows (F : in out Form; Rows : Row_Vectors.Vector);

   --  Give a control the keyboard, a text field with its caret at the end.
   --
   --  @param F The form.
   --  @param Key The control's key; nothing changes when none has it.
   procedure Focus_On (F : in out Form; Key : String);

   --  Say which control has the keyboard.
   --
   --  @param F The form.
   --  @return The key of the control with the keyboard, "" for none.
   function Focused_Key (F : Form) return String;

   --  Say whether typed text goes into a field.
   --
   --  @param F The form.
   --  @return Whether the keyboard is in a text field.
   function In_Text (F : Form) return Boolean;

   --  Hand out the field being edited, its caret and selection.
   --
   --  @param F The form.
   --  @return The text field with the keyboard; the empty one for none.
   function Focused_Text (F : Form) return Guikit.Text_Fields.Field_State;

   --  Replace the focused text field's caret and selection.
   --
   --  @param F The form.
   --  @param Field The state to take them from; its text is not taken.
   procedure Select_Text (F : in out Form; Field : Guikit.Text_Fields.Field_State);

   --  Replace the focused text field's text, which is a change.
   --
   --  @param F The form.
   --  @param Text The new text; the caret goes to its end.
   procedure Set_Text (F : in out Form; Text : String);

   --  Say where the field being edited is, for a press in its text.
   --
   --  @param F The form.
   --  @return Where the last frame drew the focused text field.
   function Drawn_Text (F : Form) return Guikit.Text_Fields.Drawn_Field;

   --  Say whether a list takes the keys first.
   --
   --  @param F The form.
   --  @return Whether a box has its list open.
   function List_Is_Open (F : Form) return Boolean;

   --  Close the open list, choosing nothing.
   --
   --  @param F The form.
   procedure Close_List (F : in out Form);

   --  A letter typed while a list is open goes to the option it begins.
   --
   --  @param F The form.
   --  @param Text What was typed.
   procedure Type_In_List (F : in out Form; Text : String);

   --  Give the form a key: an open list's, Tab and the arrows between the
   --  controls, Enter and Space on a button or a box. A text field's own keys
   --  (the caret, deleting) are the caller's (Guikit.Text_Fields).
   --
   --  @param F The form.
   --  @param Key The key.
   --  @param Modifiers What is held with it.
   --  @return Whether the form took it.
   function Handle_Key
     (F         : in out Form;
      Key       : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set) return Boolean;

   --  Give the form a press at a point of the frame last drawn.
   --
   --  @param F The form.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @return Whether a control took it.
   function Click (F : in out Form; X, Y : Integer) return Boolean;

   --  Offer the scrollbar a press: on its thumb it takes hold of it for
   --  Drag_Scrollbar, beside the thumb it turns a page.  An open list
   --  has the press and the drag instead.
   --
   --  @param F The form.
   --  @param X Pointer X in pixels.
   --  @param Y Pointer Y in pixels.
   --  @param Taken Whether the press was on the bar, and is nothing else's.
   procedure Press_Scrollbar (F : in out Form; X, Y : Integer; Taken : out Boolean);

   --  Have the thumb held since such a press follow the pointer.
   --
   --  @param F The form.
   --  @param Y Pointer Y in pixels.
   procedure Drag_Scrollbar (F : in out Form; Y : Integer);

   --  Scroll the open list, or the rows.
   --
   --  @param F The form.
   --  @param Rows How many, negative for up.
   procedure Scroll (F : in out Form; Rows : Integer);

   --  What the user did.
   --
   --  @enum Nothing No change since the last was taken.
   --  @enum Option_Chosen An option of a box, numbered in Option.
   --  @enum Text_Changed A text field's text, in Text.
   --  @enum Pressed A button.
   type Change_Kind is (Nothing, Option_Chosen, Text_Changed, Pressed);

   --  A change.
   --
   --  @field Kind What it was.
   --  @field Key The control's key.
   --  @field Option The option chosen.
   --  @field Text The text.
   type Change is record
      Kind   : Change_Kind := Nothing;
      Key    : UString;
      Option : Natural := 0;
      Text   : UString;
   end record;

   --  Hand out what the user changed.
   --
   --  @param F The form.
   --  @return The change since the last call, which is then forgotten.
   function Take_Change (F : in out Form) return Change;

   --  How tall a form is that shows Rows rows at once.
   --
   --  @param Rows How many rows, those at the foot too.
   --  @param Lines How many of them a line parts from the one before.
   --  @param Line_Height Text row height.
   --  @return The height, title and margins included.
   function Height_For (Rows : Natural; Lines : Natural; Line_Height : Positive) return Positive;

   --  How tall a panel is that shows every row.
   --
   --  @param F The form.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @return The height in pixels.
   function Natural_Height (F : Form; Line_Height : Positive) return Natural;

   --  Draw the form.
   --
   --  @param F The form.
   --  @param Title The panel's heading.
   --  @param Close_Label What a screen reader calls the close button.
   --  @param X The panel's left edge.
   --  @param Y Its top edge.
   --  @param Width Its width.
   --  @param Height Its height.
   --  @param Clip_Width Width of the frame.
   --  @param Clip_Height Height of the frame.
   --  @param Line_Height The line height in use, in framebuffer pixels.
   --  @param Focused Whether the form has the keyboard.
   --  @param Hover_X Pointer X, -1 for none.
   --  @param Hover_Y Pointer Y, -1 for none.
   --  @param Rectangles The frame's rectangles.
   --  @param Text The frame's text.
   --  @param Accessibility The frame's nodes for a screen reader.
   --  @param Has_Glyph Whether a character can be drawn; null when all can.
   procedure Build_Frame
     (F             : in out Form;
      Title         : UString;
      Close_Label   : UString;
      X             : Natural;
      Y             : Natural;
      Width         : Natural;
      Height        : Natural;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Line_Height   : Positive;
      Focused       : Boolean;
      Hover_X       : Integer;
      Hover_Y       : Integer;
      Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Has_Glyph     : access function (Codepoint : Natural) return Boolean := null);

private

   --  A control's place in the rows; 0, 0 for none.
   --
   --  @field Row The row's number.
   --  @field Cell The control's number in it.
   type Place is record
      Row  : Natural := 0;
      Cell : Natural := 0;
   end record;

   --  Where the last frame drew a control.
   --
   --  @field At_Place The control.
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field W Width in pixels.
   --  @field H Height in pixels.
   type Hit is record
      At_Place   : Place;
      X, Y, W, H : Natural := 0;
   end record;

   --  The controls the last frame drew.
   package Hit_Vectors is new Ada.Containers.Vectors (Positive, Hit);

   --  The rows and what the form keeps between frames.
   --
   --  @field Rows The rows handed over last.
   --  @field Focus The control with the keyboard.
   --  @field Edit The focused text field.
   --  @field Listed The box whose list is open.
   --  @field List The open list.
   --  @field First How many rows are scrolled off above the view.
   --  @field In_View How many of the scrolling rows the last frame showed.
   --  @field Moving How many rows scroll.
   --  @field Bar The rows' scrollbar as last drawn.
   --  @field Reveal Whether the next frame scrolls to the focus.
   --  @field Hits Where the last frame drew the controls.
   --  @field Drawn Where it drew the focused text field.
   --  @field Pending What the user changed and nobody took yet.
   type Form is record
      Rows    : Row_Vectors.Vector;
      Focus   : Place;
      Edit    : Guikit.Text_Fields.Field_State;
      Listed  : Place;
      List    : Guikit.Dropdown.List_State;
      First   : Natural := 0;
      In_View : Natural := 0;
      Moving  : Natural := 0;
      Bar     : Guikit.Scroll_Bars.Bar;
      Reveal  : Boolean := False;
      Hits    : Hit_Vectors.Vector;
      Drawn   : Guikit.Text_Fields.Drawn_Field;
      Pending : Change;
   end record;

end Guikit.Row_Form;
