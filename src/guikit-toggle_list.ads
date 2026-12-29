with Guikit.Draw;
with Guikit.Layout;
with Guikit.Input;

package Guikit.Toggle_List is
   --  A horizontal row of independent check boxes. Keep one List_State per
   --  widget and forward clicks to it after drawing the frame.

   --  Permitted side lengths in pixels at the reference line height.
   subtype Box_Length is Positive range 8 .. Positive'Last;

   --  Independent check states in left-to-right order.
   type Selection is array (Positive range <>) of Boolean;

   --  Receive the entire selection after a change.
   --
   --  @param Values New one-based selection in display order.
   type Change_Handler is access procedure (Values : Selection);

   --  Selection, focus and most recent hit boxes owned by one fixed-size row.
   type List_State (<>) is limited private;

   --  Construct an unchecked row with the requested size and spacing.
   --
   --  @param Count Number of boxes from left to right.
   --  @param On_Change Called synchronously with the new one-based selection
   --    once per selection change.
   --  @param Box_Size Side at the reference line height, at least eight pixels.
   --  @param Spacing Gap between items at the reference line height.
   --  @return A row with all boxes unchecked.
   function Create
     (Count     : Positive := 4;
      On_Change : Change_Handler := null;
      Box_Size  : Box_Length := 16;
      Spacing   : Natural := 3) return List_State;

   --  Replace or detach the synchronous selection callback.
   --
   --  @param List Row whose handler to replace.
   --  @param Handler Called on future changes. Pass null to detach.
   procedure Set_On_Change (List : in out List_State; Handler : Change_Handler);

   --  Snapshot all check states in display order.
   --
   --  @param List Row to read.
   --  @return A copy of all states, indexed from 1.
   function Status (List : List_State) return Selection;

   --  Replace all check states and notify once if any state changed.
   --
   --  @param List Row to update.
   --  @param Values New states in order.
   --
   --  @exception Constraint_Error The selection length differs from the number of boxes.
   procedure Set_Status (List : in out List_State; Values : Selection);

   --  Read one box without copying the complete selection.
   --
   --  @param List Row to read.
   --  @param Index One-based box number.
   --  @return Whether this box is checked.
   --  @exception Constraint_Error Index exceeds the number of boxes.
   function Get_Checked (List : List_State; Index : Positive) return Boolean;

   --  Programmatic changes also work on disabled boxes.
   --  @param List Row to update.
   --  @param Index One-based box number.
   --  @param Checked New state.
   --  @exception Constraint_Error Index exceeds the number of boxes.
   procedure Set_Checked (List : in out List_State; Index : Positive; Checked : Boolean);

   --  Allow or block input for the entire row while preserving individual flags.
   --
   --  @param List Row to update.
   --  @param Enabled Whether the row accepts input. Individual settings survive.
   procedure Set_Enabled (List : in out List_State; Enabled : Boolean);

   --  Allow or block input for one box.
   --
   --  @param List Row to update.
   --  @param Index One-based box number.
   --  @param Enabled Whether this box accepts input when the row is enabled.
   --  @exception Constraint_Error Index exceeds the number of boxes.
   procedure Set_Enabled (List : in out List_State; Index : Positive; Enabled : Boolean);

   --  Assign a caption and optional help text to one box.
   --
   --  @param List Row to update.
   --  @param Index One-based box number.
   --  @param Label Clickable caption and accessible name, empty for an unlabelled box.
   --  @param Tooltip Hover text and accessible description.
   --  @exception Constraint_Error Index exceeds the number of boxes.
   procedure Set_Label (List : in out List_State; Index : Positive; Label : String; Tooltip : String := "");

   --  Before the first frame all boxes are eligible. After drawing, focus
   --  is limited to enabled boxes visible in the last frame.
   --  @param List Row receiving or losing keyboard focus.
   --  @param Focused True to focus the first enabled box, False to clear focus.
   procedure Set_Focus (List : in out List_State; Focused : Boolean);

   --  Locate the box that currently receives keyboard input.
   --
   --  @param List Row to query.
   --  @return One-based focus index or zero when unfocused.
   function Focused_Index (List : List_State) return Natural;

   --  Move keyboard focus or toggle the focused box.
   --
   --  @param List Row receiving input. Click or Set_Focus first.
   --  @param Key Arrows skip disabled boxes, Home and End jump, Space toggles.
   --  @param Modifiers Modified keys are left to the application.
   --  @return Whether the row handled the key.
   function Handle_Key
     (List : in out List_State; Key : Guikit.Input.Key_Code;
      Modifiers : Guikit.Input.Modifier_Set := Guikit.Input.No_Modifiers) return Boolean;

   --  Measure the complete row before clipping.
   --
   --  @param List Row to measure.
   --  @param Line_Height Line height in framebuffer pixels.
   --  @param Include_Labels False when drawing without a text destination.
   --  @return Width including the gaps between boxes.
   function Natural_Width
     (List : List_State; Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Include_Labels : Boolean := True) return Natural;

   --  Measure the vertical space needed for the boxes and captions.
   --
   --  @param List Row to measure.
   --  @param Line_Height Line height in framebuffer pixels.
   --  @param Include_Labels False when drawing without a text destination.
   --  @return Height of the boxes and any displayed captions.
   function Natural_Height
     (List : List_State; Line_Height : Positive := Guikit.Layout.Reference_Line_Height;
      Include_Labels : Boolean := True) return Positive;

   --  Draw the row and remember its visible bounds for Click.
   --
   --  @param List Row to draw.
   --  @param X Left edge in pixels.
   --  @param Y Top edge in pixels.
   --  @param Clip_Width Drawable window width.
   --  @param Clip_Height Drawable window height.
   --  @param Rectangles Rectangle commands to append to.
   --  @param Accessibility Nodes to append to, one per visible box.
   --  @param Line_Height Line height in framebuffer pixels.
   --  @param Label Accessible name prefix, followed by the box number.
   --  @param Hover_X Pointer x, negative when absent.
   --  @param Hover_Y Pointer y.
   --  @param Text Caption destination. With null, labels only name accessibility nodes.
   --  @param Tooltips Destination for optional tooltip regions.
   procedure Build_Frame
     (List          : in out List_State;
      X, Y          : Natural;
      Clip_Width    : Natural;
      Clip_Height   : Natural;
      Rectangles    : in out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Accessibility : in out Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Line_Height   : Positive := Guikit.Layout.Reference_Line_Height;
      Label         : String := "Toggle";
      Hover_X       : Integer := -1;
      Hover_Y       : Integer := -1;
      Text          : access Guikit.Draw.Text_Command_Vectors.Vector := null;
      Tooltips      : access Guikit.Draw.Tooltip_Command_Vectors.Vector := null);

   --  Toggle the box at the pointer in the last frame.
   --
   --  @param List Row receiving the click.
   --  @param X Pointer x in pixels.
   --  @param Y Pointer y in pixels.
   --  @return One-based index changed, or zero for a miss (including gaps).
   function Click (List : in out List_State; X, Y : Integer) return Natural;

private

   --  Per-box presentation and hit testing state.
   --
   --  @field Enabled Whether the box accepts input when the row is enabled.
   --  @field Label Optional visible caption.
   --  @field Tooltip Optional hover help.
   --  @field Left Left edge of the hit area in pixels.
   --  @field Width Width of the hit area including any caption in pixels.
   type Item is record
      Enabled : Boolean := True;
      Label, Tooltip : Guikit.Draw.UString;
      Left, Width : Natural := 0;
   end record;

   --  Presentation state indexed in the same order as the selection.
   type Item_Array is array (Positive range <>) of Item;

   --  Fixed-size selection and last rendered row geometry.
   --
   --  @field Count Number of boxes set at creation.
   --  @field Values Current check states.
   --  @field Items Per-box labels and hit areas.
   --  @field On_Change Callback invoked after a selection change.
   --  @field Box_Size Side length in reference pixels.
   --  @field Spacing Gap between boxes in reference pixels.
   --  @field Enabled Whether the entire row accepts input.
   --  @field Focus One-based focused box or zero.
   --  @field Top Top of the hit region in pixels.
   --  @field Height Height of the hit region in pixels.
   --  @field Visible Number of boxes available to keyboard navigation.
   type List_State (Count : Positive) is limited record
      Values    : Selection (1 .. Count) := [others => False];
      Items     : Item_Array (1 .. Count);
      On_Change : Change_Handler;
      Box_Size  : Box_Length;
      Spacing   : Natural;
      Enabled   : Boolean := True;
      Focus     : Natural := 0;
      Top, Height : Natural := 0;
      Visible : Natural := Count;
   end record;

end Guikit.Toggle_List;
