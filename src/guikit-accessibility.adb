with A11y.Text_Lines;

package body Guikit.Accessibility is

   use type A11y.Roles.Role;
   use type A11y.Roles.Role_Focus_Behavior;
   use type Guikit.Draw.Accessibility_Role;

   function Role_Of (Role : Guikit.Draw.Accessibility_Role) return A11y.Roles.Role is
     (case Role is
         when Guikit.Draw.Role_Window        => A11y.Roles.Window,
         when Guikit.Draw.Role_Toolbar       => A11y.Roles.Tool_Bar,
         when Guikit.Draw.Role_Button        => A11y.Roles.Button,
         when Guikit.Draw.Role_Text_Input    => A11y.Roles.Text_Field,
         when Guikit.Draw.Role_List          => A11y.Roles.List,
         when Guikit.Draw.Role_List_Item     => A11y.Roles.List_Item,
         when Guikit.Draw.Role_Table         => A11y.Roles.Table,
         when Guikit.Draw.Role_Table_Row     => A11y.Roles.Row,
         when Guikit.Draw.Role_Pane          => A11y.Roles.Group,
         when Guikit.Draw.Role_Dialog        => A11y.Roles.Dialog,
         when Guikit.Draw.Role_Heading       => A11y.Roles.Heading,
         when Guikit.Draw.Role_Status        => A11y.Roles.Status,
         when Guikit.Draw.Role_Check_Box     => A11y.Roles.Check_Box,
         when Guikit.Draw.Role_Menu_Bar      => A11y.Roles.Menu_Bar,
         when Guikit.Draw.Role_Menu          => A11y.Roles.Menu,
         when Guikit.Draw.Role_Menu_Item     => A11y.Roles.Menu_Item,
         when Guikit.Draw.Role_Tab_List      => A11y.Roles.Tab_List,
         when Guikit.Draw.Role_Tab           => A11y.Roles.Tab,
         when Guikit.Draw.Role_Static_Text   => A11y.Roles.Static_Text,
         when Guikit.Draw.Role_Text_Area     => A11y.Roles.Text_Field,
         when Guikit.Draw.Role_Spin_Button   => A11y.Roles.Spin_Button,
         when Guikit.Draw.Role_Slider        => A11y.Roles.Slider,
         when Guikit.Draw.Role_Progress_Bar  => A11y.Roles.Progress_Bar,
         when Guikit.Draw.Role_Document      => A11y.Roles.Document,
         when Guikit.Draw.Role_Link          => A11y.Roles.Link,
         when Guikit.Draw.Role_Image         => A11y.Roles.Image,
         when Guikit.Draw.Role_Combo_Box     => A11y.Roles.Combo_Box);

   function States_Of (Node : Guikit.Draw.Accessibility_Node) return A11y.States.State_Set is
      Role   : constant A11y.Roles.Role := Role_Of (Node.Role);
      Result : A11y.States.State_Set := A11y.States.Empty_State_Set;
   begin
      Result (A11y.States.Visible) := True;
      Result (A11y.States.Showing) := True;
      if Node.Enabled then
         Result (A11y.States.Enabled) := True;
         Result (A11y.States.Sensitive) := True;
      end if;
      Result (A11y.States.Focused) := Node.Focused;
      Result (A11y.States.Focusable) :=
        A11y.Roles.Focus_Behavior (Role) in A11y.Roles.Focusable_When_Interactive
                                          | A11y.Roles.Focusable_When_Text_Entry;
      Result (A11y.States.Expandable) := Role = A11y.Roles.Combo_Box;
      Result (A11y.States.Expanded) := Role = A11y.Roles.Combo_Box and then Node.Selected;
      Result (A11y.States.Selectable) := A11y.Roles.Is_Selectable_Item (Role);
      if A11y.Roles.Is_Text_Entry (Role) then
         Result (A11y.States.Editable) := Node.Enabled;
         Result (A11y.States.Multi_Line) := Node.Role = Guikit.Draw.Role_Text_Area;
      end if;
      if Node.Selected then
         if A11y.Roles.Is_Selectable_Item (Role) then
            Result (A11y.States.Selected) := True;
         elsif Role = A11y.Roles.Check_Box then
            Result (A11y.States.Checked) := True;
         elsif Role = A11y.Roles.Button then
            --  The chosen member of a group of buttons (a view switcher's
            --  current view) is a pressed button, not a selected item.
            Result (A11y.States.Pressed) := True;
         end if;
      end if;
      return Result;
   end States_Of;

   function Bounds_Of (Node : Guikit.Draw.Accessibility_Node) return A11y.Geometry.Rectangle is
     ((Origin => (X => A11y.Geometry.Coordinate (Node.X), Y => A11y.Geometry.Coordinate (Node.Y)),
       Extent => (Width => A11y.Geometry.Length (Node.Width), Height => A11y.Geometry.Length (Node.Height))));

   --  Roles that hold no other node: whatever is drawn over one (a dialog
   --  over an editor's text area) is not its child.
   function Holds_No_Nodes (Role : Guikit.Draw.Accessibility_Role) return Boolean is
     (Role in Guikit.Draw.Role_Text_Input | Guikit.Draw.Role_Text_Area | Guikit.Draw.Role_Static_Text
            | Guikit.Draw.Role_Status | Guikit.Draw.Role_Heading | Guikit.Draw.Role_Progress_Bar
            | Guikit.Draw.Role_Combo_Box | Guikit.Draw.Role_Link | Guikit.Draw.Role_Image
            | Guikit.Draw.Role_Slider | Guikit.Draw.Role_Spin_Button);

   function Lines_Of (Lines : Guikit.Draw.Accessibility_Line_Vectors.Vector)
     return A11y.Text_Lines.Line_Vectors.Vector
   is
      Result : A11y.Text_Lines.Line_Vectors.Vector;
   begin
      for L of Lines loop
         Result.Append
           (A11y.Text_Lines.Line'
              (First  => L.First,
               Bounds => (Origin => (X => A11y.Geometry.Coordinate (L.X), Y => A11y.Geometry.Coordinate (L.Y)),
                          Extent => (Width => A11y.Geometry.Length (L.Width),
                                     Height => A11y.Geometry.Length (L.Height)))));
      end loop;
      return Result;
   end Lines_Of;

   function Tree_Of (Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector) return A11y.Hosts.Tree is
     (Tree_Of (Nodes, Guikit.Draw.Accessibility_Detail_Vectors.Empty_Vector));

   function Tree_Of
     (Nodes   : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Details : Guikit.Draw.Accessibility_Detail_Vectors.Vector)
      return A11y.Hosts.Tree
   is
      Flat   : A11y.Hosts.Node_Vectors.Vector;
      Result : A11y.Hosts.Tree;
   begin
      Flat.Reserve_Capacity (Nodes.Length);
      for Index in Nodes.First_Index .. Nodes.Last_Index loop
         declare
            Node : Guikit.Draw.Accessibility_Node renames Nodes (Index);
            More : constant Guikit.Draw.Accessibility_Detail :=
              (if Index <= Details.Last_Index then Details (Index) else (others => <>));
         begin
            Flat.Append
              (A11y.Hosts.Node'
                 (Role        => Role_Of (Node.Role),
                  Bounds      => Bounds_Of (Node),
                  Name        => Node.Name,
                  Description => Node.Description,
                  States      => States_Of (Node),
                  Parent      => 0,
                  Has_Content => More.Has_Content,
                  Content     => More.Content,
                  Caret       => More.Caret,
                  Selection_First => More.Selection_First,
                  Selection_Last  => More.Selection_Last,
                  Level       => More.Level,
                  Value       => More.Value,
                  Lines       => Lines_Of (More.Lines)));
         end;
      end loop;
      Result := A11y.Hosts.Nested (Flat);
      --  A node nested in one that holds none moves up to that node's own
      --  container. Each parent is earlier in no particular order, so follow
      --  the original chain: a moved parent only ever moves to an ancestor.
      for Index in Result.Nodes.First_Index .. Result.Nodes.Last_Index loop
         declare
            Parent : Natural := Result.Nodes (Index).Parent;
         begin
            while Parent /= 0 and then Holds_No_Nodes (Nodes (Parent).Role) loop
               Parent := Result.Nodes (Parent).Parent;
            end loop;
            Result.Nodes (Index).Parent := Parent;
         end;
      end loop;
      return Result;
   end Tree_Of;

   procedure Combine
     (Windows  : Window_Tree_Vectors.Vector;
      Active   : Window_Id;
      Combined : out A11y.Hosts.Tree;
      Spans    : out Window_Span_Vectors.Vector) is
   begin
      Combined := (others => <>);
      Spans.Clear;
      for Each of Windows loop
         declare
            Offset : constant Natural := Natural (Combined.Nodes.Length);
            Root   : Boolean := True;
         begin
            Spans.Append
              (Window_Span'(Window => Each.Window, Offset => Offset, Count => Natural (Each.Tree.Nodes.Length)));
            for Item of Each.Tree.Nodes loop
               declare
                  Copy : A11y.Hosts.Node := Item;
               begin
                  Copy.Parent := (if Item.Parent = 0 then 0 else Item.Parent + Offset);
                  --  The window's root is its first node without a parent:
                  --  the active window's is the active one.
                  if Item.Parent = 0 and then Root then
                     Copy.States (A11y.States.Active) := Each.Window = Active and then Active /= No_Window;
                     Root := False;
                  end if;
                  Combined.Nodes.Append (Copy);
               end;
            end loop;
            if Each.Window = Active and then Active /= No_Window and then Each.Tree.Focused /= 0 then
               Combined.Focused := Each.Tree.Focused + Offset;
            end if;
         end;
      end loop;
   end Combine;

   procedure Locate
     (Spans  : Window_Span_Vectors.Vector;
      Node   : Natural;
      Window : out Window_Id;
      Local  : out Natural) is
   begin
      Window := No_Window;
      Local := 0;
      for Part of Spans loop
         if Node > Part.Offset and then Node - Part.Offset <= Part.Count then
            Window := Part.Window;
            Local := Node - Part.Offset;
            return;
         end if;
      end loop;
   end Locate;

   function Box_Of (Item : A11y.Hosts.Request) return Pixel_Box is
      use type A11y.Geometry.Coordinate;
      Limit : constant A11y.Geometry.Coordinate := A11y.Geometry.Coordinate (Natural'Last);

      function Clipped (Value : A11y.Geometry.Coordinate) return Natural is
        (Natural (A11y.Geometry.Coordinate'Min (A11y.Geometry.Coordinate'Max (Value, 0), Limit)));
   begin
      return
        (X      => Clipped (Item.Bounds.Origin.X),
         Y      => Clipped (Item.Bounds.Origin.Y),
         Width  => Clipped (A11y.Geometry.Coordinate (Item.Bounds.Extent.Width)),
         Height => Clipped (A11y.Geometry.Coordinate (Item.Bounds.Extent.Height)));
   end Box_Of;

   --  Start + Size / 2 without overflow.
   function Middle (Start, Size : Natural) return Natural is
     (if Size / 2 > Natural'Last - Start then Natural'Last else Start + Size / 2);

   function Centre_X (Item : A11y.Hosts.Request) return Natural is
      Box : constant Pixel_Box := Box_Of (Item);
   begin
      return Middle (Box.X, Box.Width);
   end Centre_X;

   function Centre_Y (Item : A11y.Hosts.Request) return Natural is
      Box : constant Pixel_Box := Box_Of (Item);
   begin
      return Middle (Box.Y, Box.Height);
   end Centre_Y;

end Guikit.Accessibility;
