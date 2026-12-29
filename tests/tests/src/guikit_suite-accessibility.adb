with Ada.Strings.Unbounded;

with AUnit;
with AUnit.Assertions;
with AUnit.Test_Cases;

with A11y.Geometry;
with A11y.Hosts;
with A11y.Results;
with A11y.Roles;
with A11y.States;

with Guikit.Accessibility;
with Guikit.Accessibility.Session;
with Guikit.Command_Palette;
with Guikit.Draw;

package body Guikit_Suite.Accessibility is

   use AUnit.Assertions;
   use Ada.Strings.Unbounded;
   use type A11y.Roles.Role;
   use type A11y.Results.Status_Code;
   use type A11y.Geometry.Coordinate;
   use type Guikit.Accessibility.Pixel_Box;
   use type Guikit.Accessibility.Window_Id;

   package GA renames Guikit.Accessibility;
   package Session renames Guikit.Accessibility.Session;

   type Accessibility_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding function Name (T : Accessibility_Test_Case) return AUnit.Message_String;
   overriding procedure Register_Tests (T : in out Accessibility_Test_Case);

   procedure Test_Roles_And_States (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Tree_Of_Frame_Nodes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Command_Palette_Tree (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Combine_And_Locate (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Requests_Act_At_Centre (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Session_Quiet_Publish (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Session_Stop_Is_Final (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Tree_Of_Details (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (T : Accessibility_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("guikit accessibility");
   end Name;

   overriding procedure Register_Tests (T : in out Accessibility_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine
        (T, Test_Roles_And_States'Access, "roles and states are published as a screen reader hears them");
      Register_Routine (T, Test_Tree_Of_Frame_Nodes'Access, "frame nodes nest by geometry, in order, with one focus");
      Register_Routine
        (T, Test_Command_Palette_Tree'Access,
         "the command palette describes itself as one dialog, its results as one list");
      Register_Routine
        (T, Test_Combine_And_Locate'Access, "windows combine into one tree and requests route back to their window");
      Register_Routine (T, Test_Requests_Act_At_Centre'Access, "a request acts at its node's centre");
      Register_Routine
        (T, Test_Session_Quiet_Publish'Access, "unheard changes wait out each window's own quiet interval");
      Register_Routine (T, Test_Session_Stop_Is_Final'Access, "after Stop nothing registers the application again");
      Register_Routine
        (T, Test_Tree_Of_Details'Access, "a node's text, caret, selection, level and value reach the host");
   end Register_Tests;

   function Node
     (Role     : Guikit.Draw.Accessibility_Role;
      X, Y     : Natural;
      Width    : Natural;
      Height   : Natural;
      Name     : String := "";
      Selected : Boolean := False;
      Focused  : Boolean := False;
      Enabled  : Boolean := True)
      return Guikit.Draw.Accessibility_Node is
     ((Role        => Role,
       X           => X,
       Y           => Y,
       Width       => Width,
       Height      => Height,
       Name        => To_Unbounded_String (Name),
       Description => Null_Unbounded_String,
       Enabled     => Enabled,
       Selected    => Selected,
       Focused     => Focused));

   --  A window with a toolbar holding a pressed view button, a filter field
   --  and a list of two items, the second selected and focused.
   function Window_Nodes (Height : Positive := 300) return Guikit.Draw.Accessibility_Node_Vectors.Vector is
      Result : Guikit.Draw.Accessibility_Node_Vectors.Vector;
   begin
      Result.Append (Node (Guikit.Draw.Role_Window, 0, 0, 400, Height, "window"));
      --  Drawn before the toolbar that holds it.
      Result.Append (Node (Guikit.Draw.Role_Button, 0, 0, 40, 30, "icons", Selected => True));
      Result.Append (Node (Guikit.Draw.Role_Toolbar, 0, 0, 400, 30, "toolbar"));
      Result.Append (Node (Guikit.Draw.Role_Text_Input, 200, 0, 200, 30, "filter"));
      Result.Append (Node (Guikit.Draw.Role_List, 0, 30, 400, 200, "items"));
      Result.Append (Node (Guikit.Draw.Role_List_Item, 0, 30, 400, 20, "alpha"));
      Result.Append (Node (Guikit.Draw.Role_List_Item, 0, 50, 400, 20, "beta", Selected => True, Focused => True));
      return Result;
   end Window_Nodes;

   procedure Test_Roles_And_States (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      function States (Item : Guikit.Draw.Accessibility_Node) return A11y.States.State_Set renames GA.States_Of;
   begin
      Assert (GA.Role_Of (Guikit.Draw.Role_Text_Input) = A11y.Roles.Text_Field, "a text input is a text field");
      Assert (GA.Role_Of (Guikit.Draw.Role_Pane) = A11y.Roles.Group, "a pane is a group");
      Assert (GA.Role_Of (Guikit.Draw.Role_Document) = A11y.Roles.Document, "document container");
      Assert (GA.Role_Of (Guikit.Draw.Role_Slider) = A11y.Roles.Slider, "adjustable slider");
      Assert (GA.Role_Of (Guikit.Draw.Role_Link) = A11y.Roles.Link, "link action");
      Assert (GA.Role_Of (Guikit.Draw.Role_Image) = A11y.Roles.Image, "image alternative");
      Assert (GA.Role_Of (Guikit.Draw.Role_Table_Row) = A11y.Roles.Row, "a table row is a row");
      Assert (GA.Role_Of (Guikit.Draw.Role_Menu_Item) = A11y.Roles.Menu_Item, "a menu item is a menu item");
      Assert (GA.Role_Of (Guikit.Draw.Role_Text_Area) = A11y.Roles.Text_Field, "a text area is a text field");
      Assert (States (Node (Guikit.Draw.Role_List_Item, 0, 0, 1, 1, Selected => True)) (A11y.States.Selected),
              "a selected list item is selected");
      Assert (States (Node (Guikit.Draw.Role_List_Item, 0, 0, 1, 1)) (A11y.States.Selectable),
              "a list item is selectable");
      declare
         Pressed : constant A11y.States.State_Set :=
           States (Node (Guikit.Draw.Role_Button, 0, 0, 1, 1, Selected => True));
      begin
         Assert (Pressed (A11y.States.Pressed) and then not Pressed (A11y.States.Selected),
                 "a selected button is pressed, not a selected item");
         Assert (Pressed (A11y.States.Focusable), "a button is focusable");
      end;
      Assert (States (Node (Guikit.Draw.Role_Check_Box, 0, 0, 1, 1, Selected => True)) (A11y.States.Checked),
              "a selected check box is checked");
      Assert (GA.Role_Of (Guikit.Draw.Role_Combo_Box) = A11y.Roles.Combo_Box
              and then States (Node (Guikit.Draw.Role_Combo_Box, 0, 0, 1, 1, Selected => True)) (A11y.States.Expanded)
              and then States (Node (Guikit.Draw.Role_Combo_Box, 0, 0, 1, 1)) (A11y.States.Expandable)
              and then not States (Node (Guikit.Draw.Role_Combo_Box, 0, 0, 1, 1)) (A11y.States.Expanded),
              "a combo box says whether its list is open");
      Assert (States (Node (Guikit.Draw.Role_Text_Area, 0, 0, 1, 1)) (A11y.States.Multi_Line),
              "a text area is multi-line");
      Assert (not States (Node (Guikit.Draw.Role_Button, 0, 0, 1, 1, Enabled => False)) (A11y.States.Enabled),
              "a disabled button is not enabled");
      Assert (States (Node (Guikit.Draw.Role_Heading, 0, 0, 1, 1, Focused => True)) (A11y.States.Focused)
                and then not States (Node (Guikit.Draw.Role_Heading, 0, 0, 1, 1)) (A11y.States.Focusable),
              "focus is as drawn; a heading is not focusable");
      Assert (A11y.States.Validate (States (Node (Guikit.Draw.Role_List_Item, 0, 0, 1, 1, Selected => True)))
                .Status = A11y.Results.Success,
              "the state set of a selected item is valid");
   end Test_Roles_And_States;

   procedure Test_Tree_Of_Frame_Nodes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Tree : constant A11y.Hosts.Tree := GA.Tree_Of (Window_Nodes);
   begin
      Assert (Natural (Tree.Nodes.Length) = 7, "every frame node is a tree node");
      Assert (Tree.Nodes (1).Parent = 0 and then Tree.Nodes (1).Role = A11y.Roles.Window,
              "the window is the root");
      Assert (Tree.Nodes (2).Parent = 3, "the button nests in the toolbar drawn after it");
      Assert (Tree.Nodes (3).Parent = 1, "the toolbar nests in the window");
      Assert (Tree.Nodes (4).Parent = 3, "the filter field nests in the toolbar");
      Assert (Tree.Nodes (6).Parent = 5 and then Tree.Nodes (7).Parent = 5, "the items nest in the list");
      Assert (Tree.Focused = 7, "the focused item is the tree's focus");
      Assert (To_String (Tree.Nodes (7).Name) = "beta", "names are kept");
      Assert (GA.Tree_Of (Guikit.Draw.Accessibility_Node_Vectors.Empty_Vector).Nodes.Is_Empty,
              "no nodes make an empty tree");
      --  A dialog drawn over a text area, its field over the dialog: neither
      --  is the text area's child.
      declare
         Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      begin
         Nodes.Append (Node (Guikit.Draw.Role_Window, 0, 0, 400, 300, "window"));
         Nodes.Append (Node (Guikit.Draw.Role_Pane, 0, 0, 400, 280, "body"));
         Nodes.Append (Node (Guikit.Draw.Role_Text_Area, 0, 0, 400, 260, "main.adb"));
         Nodes.Append (Node (Guikit.Draw.Role_Dialog, 50, 50, 300, 100, "palette"));
         Nodes.Append (Node (Guikit.Draw.Role_Text_Input, 60, 60, 280, 20, "query"));
         Nodes.Append (Node (Guikit.Draw.Role_Status, 60, 100, 100, 20, "none"));
         declare
            Over : constant A11y.Hosts.Tree := GA.Tree_Of (Nodes);
         begin
            Assert (Over.Nodes (3).Parent = 2, "the text area nests in its pane");
            Assert (Over.Nodes (4).Parent = 2, "a dialog over a text area nests in the text area's container");
            Assert (Over.Nodes (5).Parent = 4 and then Over.Nodes (6).Parent = 4,
                    "the dialog's own nodes stay its children");
         end;
      end;
   end Test_Tree_Of_Frame_Nodes;

   procedure Test_Tree_Of_Details (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Nodes   : constant Guikit.Draw.Accessibility_Node_Vectors.Vector := Window_Nodes;
      Details : Guikit.Draw.Accessibility_Detail_Vectors.Vector;
      Lines   : Guikit.Draw.Accessibility_Line_Vectors.Vector;
   begin
      Lines.Append (Guikit.Draw.Accessibility_Line'(First => 0, X => 1, Y => 2, Width => 30, Height => 8));
      Lines.Append (Guikit.Draw.Accessibility_Line'(First => 3, X => -4, Y => 10, Width => 20, Height => 8));
      Details.Append (Guikit.Draw.Accessibility_Detail'(others => <>));
      Details.Append (Guikit.Draw.Accessibility_Detail'(Value => To_Unbounded_String ("on"), others => <>));
      Details.Append (Guikit.Draw.Accessibility_Detail'(Level => 2, others => <>));
      Details.Append
        (Guikit.Draw.Accessibility_Detail'
           (Has_Content => True, Content => To_Unbounded_String ("needle"), Caret => 3,
            Selection_First => 1, Selection_Last => 4, Lines => Lines, others => <>));
      declare
         Tree : constant A11y.Hosts.Tree := GA.Tree_Of (Nodes, Details);
         Plain : constant A11y.Hosts.Tree := GA.Tree_Of (Nodes);
      begin
         Assert (Natural (Tree.Nodes.Length) = Natural (Nodes.Length), "details add no nodes");
         Assert (To_String (Tree.Nodes (2).Value) = "on", "a node's value is carried");
         Assert (Tree.Nodes (3).Level = 2, "a node's level is carried");
         Assert (Tree.Nodes (4).Has_Content and then To_String (Tree.Nodes (4).Content) = "needle"
                   and then Tree.Nodes (4).Caret = 3 and then Tree.Nodes (4).Selection_First = 1
                   and then Tree.Nodes (4).Selection_Last = 4,
                 "a node's text, caret and selection are carried");
         Assert (Natural (Tree.Nodes (4).Lines.Length) = 2 and then Tree.Nodes (4).Lines (2).First = 3
                   and then Integer (Tree.Nodes (4).Lines (2).Bounds.Origin.X) = -4
                   and then Integer (Tree.Nodes (4).Lines (2).Bounds.Origin.Y) = 10
                   and then Natural (Tree.Nodes (4).Lines (2).Bounds.Extent.Width) = 20
                   and then Natural (Tree.Nodes (4).Lines (1).Bounds.Extent.Height) = 8,
                 "and its lines, each where it is drawn");
         Assert (Tree.Nodes (3).Lines.Is_Empty, "a node without lines has none");
         Assert (not Tree.Nodes (5).Has_Content and then Tree.Nodes (5).Caret = -1 and then Tree.Nodes (5).Level = 0,
                 "a node past the details has none");
         for Index in Tree.Nodes.First_Index .. Tree.Nodes.Last_Index loop
            Assert (Tree.Nodes (Index).Parent = Plain.Nodes (Index).Parent
                      and then Tree.Nodes (Index).Role = Plain.Nodes (Index).Role,
                    "details change neither nesting nor roles");
         end loop;
      end;
   end Test_Tree_Of_Details;

   procedure Test_Command_Palette_Tree (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Guikit.Draw.Accessibility_Role;
      package CP renames Guikit.Command_Palette;
      P        : CP.Palette;
      Commands : CP.Command_Vectors.Vector;
      Rects    : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text     : Guikit.Draw.Text_Command_Vectors.Vector;
      Icons    : Guikit.Draw.Icon_Command_Vectors.Vector;
      Nodes    : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Roots    : Natural := 0;
      Items    : Natural := 0;
      Lists    : Natural := 0;
      List     : Natural := 0;

      procedure Add (Label : String) is
      begin
         Commands.Append
           (CP.Command'(Id         => Natural (Commands.Length) + 1,
                        Identifier => To_Unbounded_String (Label),
                        Label      => To_Unbounded_String (Label),
                        Enabled    => True,
                        others     => <>));
      end Add;
   begin
      Add ("Firefox");
      Add ("Files");
      CP.Set_Commands (P, Commands);
      CP.Set_Results_Name (P, "Applications");
      CP.Build_Frame (P, 0, 0, 400, 300, 400, 300, True, -1, -1, Rects, Text, Icons, Nodes);
      declare
         Tree : constant A11y.Hosts.Tree := GA.Tree_Of (Nodes);
      begin
         for Index in Tree.Nodes.First_Index .. Tree.Nodes.Last_Index loop
            declare
               Item : constant A11y.Hosts.Node := Tree.Nodes (Index);
            begin
               if Item.Parent = 0 then
                  Roots := Roots + 1;
                  Assert (Item.Role = A11y.Roles.Dialog, "the palette's root is its dialog");
               end if;
               if Item.Role = A11y.Roles.List then
                  Lists := Lists + 1;
                  List := Index;
                  Assert (Item.Name = "Applications", "the result list is named as Set_Results_Name says");
                  Assert (Item.Parent /= 0 and then Tree.Nodes (Item.Parent).Role = A11y.Roles.Dialog,
                          "the result list sits in the dialog");
               end if;
            end;
         end loop;
         for Item of Tree.Nodes loop
            if Item.Role = A11y.Roles.List_Item then
               Items := Items + 1;
               Assert (List /= 0 and then Item.Parent = List, "each result row is an item of the result list");
            end if;
         end loop;
         Assert (Roots = 1, "the palette is one tree");
         Assert (Lists = 1, "the results are one list");
         Assert (Items = 2, "each result is a list item");
         Assert (Tree.Focused /= 0 and then Tree.Nodes (Tree.Focused).Role = A11y.Roles.Text_Field,
                 "the focused search field is the tree's focus");
      end;

      --  Without a name of its own the list takes the panel's title; with no
      --  result there is no list, only the empty state.
      CP.Set_Results_Name (P, "");
      CP.Set_Configuration (P, CP.Configuration'(Title => To_Unbounded_String ("Commands"), others => <>));
      CP.Build_Frame (P, 0, 0, 400, 300, 400, 300, True, -1, -1, Rects, Text, Icons, Nodes);
      Assert ((for some Item of Nodes =>
                 Item.Role = Guikit.Draw.Role_List and then To_String (Item.Name) = "Commands"),
              "an unnamed result list takes the title");
      CP.Set_Query (P, "zzz");
      CP.Build_Frame (P, 0, 0, 400, 300, 400, 300, True, -1, -1, Rects, Text, Icons, Nodes);
      Assert ((for all Item of Nodes => Item.Role /= Guikit.Draw.Role_List), "no result, no list");
   end Test_Command_Palette_Tree;

   procedure Test_Combine_And_Locate (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Windows  : GA.Window_Tree_Vectors.Vector;
      Combined : A11y.Hosts.Tree;
      Spans    : GA.Window_Span_Vectors.Vector;
      Window   : GA.Window_Id;
      Local    : Natural;
   begin
      Windows.Append (GA.Window_Tree'(Window => 3, Tree => GA.Tree_Of (Window_Nodes)));
      Windows.Append (GA.Window_Tree'(Window => 8, Tree => GA.Tree_Of (Window_Nodes (Height => 200))));
      GA.Combine (Windows, Active => 8, Combined => Combined, Spans => Spans);
      Assert (Natural (Combined.Nodes.Length) = 14, "both windows' nodes are in the application tree");
      Assert (Combined.Nodes (1).Parent = 0 and then Combined.Nodes (8).Parent = 0, "each window is a root");
      Assert (Combined.Nodes (9).Parent = 10, "a window's parents are moved with its nodes");
      Assert (Combined.Nodes (8).States (A11y.States.Active)
                and then not Combined.Nodes (1).States (A11y.States.Active),
              "only the active window's root is active");
      Assert (Combined.Focused = 14, "the active window's focus is the application's");
      Assert (Natural (Spans.Length) = 2 and then Spans (2).Offset = 7 and then Spans (2).Count = 7,
              "each window's span is where its nodes stand");
      GA.Locate (Spans, 9, Window, Local);
      Assert (Window = 8 and then Local = 2, "a node routes to its window and its index there");
      GA.Locate (Spans, 7, Window, Local);
      Assert (Window = 3 and then Local = 7, "the last node of the first window routes there");
      GA.Locate (Spans, 15, Window, Local);
      Assert (Window = GA.No_Window and then Local = 0, "a node no window holds routes nowhere");
      GA.Combine (Windows, Active => GA.No_Window, Combined => Combined, Spans => Spans);
      Assert (Combined.Focused = 0, "with no active window there is no focus");
   end Test_Combine_And_Locate;

   procedure Test_Requests_Act_At_Centre (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Item : constant A11y.Hosts.Request :=
        (Kind   => A11y.Hosts.Activate_Request,
         Node   => 4,
         Bounds => (Origin => (X => 10, Y => 20), Extent => (Width => 100, Height => 30)));
      Off  : constant A11y.Hosts.Request :=
        (Kind   => A11y.Hosts.Focus_Request,
         Node   => 1,
         Bounds => (Origin => (X => -5, Y => A11y.Geometry.Coordinate'Last), Extent => (Width => 9, Height => 9)));
   begin
      Assert (GA.Centre_X (Item) = 60 and then GA.Centre_Y (Item) = 35, "a request acts at its node's centre");
      Assert (GA.Box_Of (Item) = (X => 10, Y => 20, Width => 100, Height => 30), "the request's box is its node's");
      Assert (GA.Box_Of (Off).X = 0 and then GA.Box_Of (Off).Y = Natural'Last
                and then GA.Centre_Y (Off) = Natural'Last,
              "a box outside the pixels is clipped, never raising");
      Assert (GA.Publish_Due (First => True, Listening => False, Quiet_Passed => False)
                and then GA.Publish_Due (First => False, Listening => True, Quiet_Passed => False)
                and then GA.Publish_Due (First => False, Listening => False, Quiet_Passed => True)
                and then not GA.Publish_Due (First => False, Listening => False, Quiet_Passed => False),
              "a first, heard or quiet-enough tree is due; nothing else");
   end Test_Requests_Act_At_Centre;

   procedure Test_Session_Quiet_Publish (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Busy   : constant GA.Window_Id := 101;
      Quiet  : constant GA.Window_Id := 102;
      Before : Natural;

      function Published return Boolean is (Session.Host_Publishes /= Before);
   begin
      Session.Start;
      Session.Ignore_Listeners (True);
      Before := Session.Host_Publishes;
      Session.Publish (Busy, Window_Nodes (100));
      Assert (Published, "a window's first tree goes to the host at once");
      Assert (A11y.Hosts.Last_Publish_Status = A11y.Results.Success,
              "the tree reaches the host provider or its validating fallback");
      Before := Session.Host_Publishes;
      Session.Publish (Quiet, Window_Nodes (100));
      Assert (Published and then Session.Published_Windows = 2, "the second window's first tree goes too");
      Before := Session.Host_Publishes;
      Session.Publish (Quiet, Window_Nodes (100));
      Assert (not Published and then Session.Waiting_Windows = 0, "unchanged nodes publish and wait for nothing");
      --  An hour ahead, so a slow runner is still inside the interval.
      Session.Shift_Publish_Times (3_600.0);
      Before := Session.Host_Publishes;
      Session.Publish (Busy, Window_Nodes (200));
      Assert (not Published and then Session.Waiting_Windows = 1, "a change inside the quiet interval waits");
      Session.Service;
      Assert (not Published and then Session.Waiting_Windows = 1, "and keeps waiting while the interval runs");
      Session.Shift_Publish_Times (-(3_600.0 + GA.Quiet_Publish_Interval + 0.1));
      Session.Service;
      Assert (Published and then Session.Waiting_Windows = 0, "once it has passed, Service publishes what waited");
      Before := Session.Host_Publishes;
      Session.Publish (Quiet, Window_Nodes (250));
      Assert (Published, "one window's publication does not hold back another's change");
      declare
         More : Guikit.Draw.Accessibility_Detail_Vectors.Vector;
      begin
         More.Append (Guikit.Draw.Accessibility_Detail'(Value => To_Unbounded_String ("x"), others => <>));
         Session.Shift_Publish_Times (-(GA.Quiet_Publish_Interval + 0.1));
         Before := Session.Host_Publishes;
         Session.Publish (Quiet, Window_Nodes (250), More);
         Assert (Published, "a change in a node's details alone is published");
         Before := Session.Host_Publishes;
         Session.Publish (Quiet, Window_Nodes (250), More);
         Assert (not Published, "unchanged details are no change");
         Session.Announce ("a message");
         Session.Announce ("an urgent one", Assertive => True);
      end;
      Before := Session.Host_Publishes;
      Session.Set_Active (Quiet);
      Assert (Published and then Session.Active_Window = Quiet, "a newly active window republishes the tree");
      Before := Session.Host_Publishes;
      Session.Set_Active (Quiet);
      Assert (not Published, "only a change of the active window is news");
      Session.Forget (Quiet);
      Assert (Session.Active_Window = GA.No_Window and then Session.Published_Windows = 1,
              "a forgotten window leaves the tree and is no longer active");
      declare
         Window : GA.Window_Id;
         Item   : A11y.Hosts.Request;
         Asked  : constant Boolean := Session.Next_Request (Window, Item);
      begin
         Assert (not Asked and then Window = GA.No_Window, "no request waits where no screen reader asked");
      end;
      Session.Forget (Busy);
      Assert (Session.Published_Windows = 0, "the last window closing empties the tree");
      Session.Ignore_Listeners (False);
      Session.Stop;
   exception
      when others =>
         Session.Ignore_Listeners (False);
         Session.Stop;
         raise;
   end Test_Session_Quiet_Publish;

   procedure Test_Session_Stop_Is_Final (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Window : constant GA.Window_Id := 201;
      Other  : constant GA.Window_Id := 202;
      Before : Natural;
   begin
      Session.Start;
      Session.Start;
      Before := Session.Host_Publishes;
      Session.Publish (Window, Window_Nodes);
      Session.Publish (Other, Window_Nodes);
      Assert (Session.Host_Publishes /= Before, "before Stop, a window's first tree is published");
      Session.Stop;
      Session.Stop;
      Assert (Session.Published_Windows = 0, "Stop forgets every window");
      Before := Session.Host_Publishes;
      Session.Publish (Window, Window_Nodes);
      Assert (Session.Published_Windows = 0, "a frame drawn after Stop is not published");
      Session.Set_Active (Window);
      Assert (Session.Active_Window = GA.No_Window, "a window made active after Stop is not announced");
      Session.Forget (Window);
      Session.Forget (Other);
      Assert (Session.Host_Publishes = Before, "after Stop, drawing, activating and closing hand the host no tree");
   exception
      when others =>
         Session.Stop;
         raise;
   end Test_Session_Stop_Is_Final;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Accessibility_Test_Case));
      return Result;
   end Suite;

end Guikit_Suite.Accessibility;
