with Ada.Strings.Unbounded;

with Guikit.Draw;
with Guikit.Row_Form;

with Guikit.Regexp_Builder;

generic
   with function Text
     (Key          : String;
      First        : String := "";
      First_Value  : String := "";
      Second       : String := "";
      Second_Value : String := "") return String;
package Guikit.Regexp_Forms is
   --  The regexp helper as a form: the rows that show a draft of an
   --  expression, and what a change in one of them does to it. It knows no
   --  window: an application shows it over its own, and brings its wording.
   --  @formal Text The application's text for a key of the helper (regexp.*),
   --    with up to two named values filled in: {First} by First_Value,
   --    {Second} by Second_Value; "" names none.

   use Guikit.Regexp_Builder;
   package RF renames Guikit.Row_Form;

   --  Where the helper starts.
   --
   --  @param Text What is in the field it is opened from.
   --  @param Is_Expression Whether that is an expression, or words as they
   --    are.
   --  @return The draft for it.
   function Draft_For (Text : String; Is_Expression : Boolean) return Draft;

   --  The control the helper gives the keyboard as it opens.
   --
   --  @param Item The draft the helper starts with.
   --  @return The control that gets the keyboard first.
   function First_Field (Item : Draft) return String;

   --  The rows that show a draft.
   --
   --  @param Item The draft.
   --  @param Tried_On The names or lines it is tried on.
   --  @return The rows that show it.
   function Rows_Of (Item : Draft; Tried_On : Samples) return RF.Row_Vectors.Vector;

   --  Say whether a draft can be applied.
   --
   --  @param Item The draft.
   --  @return Whether its expression can be taken over.
   function Is_Right (Item : Draft) return Boolean;

   --  What a change left the helper with.
   --
   --  @enum Goes_On It stays open.
   --  @enum Cancelled It was cancelled.
   --  @enum Accepted Its expression is to be taken over.
   type Outcome is (Goes_On, Cancelled, Accepted);

   --  Follow a change made in the form; its rows are to be made anew then.
   --
   --  @param Item The draft.
   --  @param What The change.
   --  @param Focus The control the keyboard goes to then; "" for where it is.
   --  @param Answer What becomes of the helper.
   procedure Follow
     (Item   : in out Draft;
      What   : RF.Change;
      Focus  : out Ada.Strings.Unbounded.Unbounded_String;
      Answer : out Outcome);

   --  Draw the form in its panel.
   --
   --  @param Form The form.
   --  @param X The panel's left edge.
   --  @param Y The panel's top edge.
   --  @param Width The panel's width.
   --  @param Height The panel's height.
   --  @param Clip_Width The window's width.
   --  @param Clip_Height The window's height.
   --  @param Line_Height Text line height in pixels.
   --  @param Focused Whether it has the keyboard.
   --  @param Hover_X The pointer's X, -1 for none.
   --  @param Hover_Y The pointer's Y, -1 for none.
   --  @param Rectangles What to draw.
   --  @param Text The text to draw.
   --  @param Accessibility The controls as a screen reader reads them.
   procedure Draw
     (Form          : in out RF.Form;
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
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector);

end Guikit.Regexp_Forms;
