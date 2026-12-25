with Ada.Containers.Ordered_Maps;
with Ada.Real_Time;

package body Guikit.Accessibility.Session is

   use type Ada.Real_Time.Time;
   use type Guikit.Draw.Accessibility_Node_Vectors.Vector;
   use type Guikit.Draw.Accessibility_Detail_Vectors.Vector;

   --  What a window's tree is built from: its frame nodes and their details.
   type Input is record
      Nodes   : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Details : Guikit.Draw.Accessibility_Detail_Vectors.Vector;
   end record;

   function Same_Input (Left, Right : Input) return Boolean is
     (Left.Nodes = Right.Nodes and then Left.Details = Right.Details);

   function Same_Tree (Left, Right : A11y.Hosts.Tree) return Boolean is
     (A11y.Hosts.Node_Vectors."=" (Left.Nodes, Right.Nodes) and then Left.Focused = Right.Focused);

   --  Each open window's last published tree, by window: the order the
   --  application tree puts them in.
   package Window_Trees is new Ada.Containers.Ordered_Maps
     (Key_Type => Window_Id, Element_Type => A11y.Hosts.Tree, "=" => Same_Tree);

   --  The frame nodes each window's tree was built from. A pointer move
   --  redraws a frame but mostly leaves these as they were: compared first,
   --  in one pass, they spare the nesting that gives the tree its parents.
   package Window_Nodes is new Ada.Containers.Ordered_Maps
     (Key_Type     => Window_Id,
      Element_Type => Input,
      "="          => Same_Input);

   package Publish_Times is new Ada.Containers.Ordered_Maps
     (Key_Type => Window_Id, Element_Type => Ada.Real_Time.Time);

   package Native_Handles is new Ada.Containers.Ordered_Maps
     (Key_Type => Window_Id, Element_Type => System.Address, "=" => System."=");

   Trees        : Window_Trees.Map;
   Inputs       : Window_Nodes.Map;
   --  Changed nodes held back by their window's quiet interval.
   Waiting      : Window_Nodes.Map;
   Last_Publish : Publish_Times.Map;
   Handles      : Native_Handles.Map;
   Spans        : Window_Span_Vectors.Vector;
   Focused      : Window_Id := No_Window;

   --  Between Stop and the next Start: nothing registers again.
   Stopped : Boolean := False;

   Listeners_Ignored : Boolean := False;

   Publish_Count : Natural := 0;

   procedure Ignore_Listeners (Ignore : Boolean) is
   begin
      Listeners_Ignored := Ignore;
   end Ignore_Listeners;

   procedure Shift_Publish_Times (By : Duration) is
   begin
      for Position in Last_Publish.Iterate loop
         Last_Publish.Replace_Element
           (Position, Publish_Times.Element (Position) + Ada.Real_Time.To_Time_Span (By));
      end loop;
   end Shift_Publish_Times;

   function Host_Publishes return Natural is (Publish_Count);

   function Published_Windows return Natural is (Natural (Trees.Length));

   function Waiting_Windows return Natural is (Natural (Waiting.Length));

   function Active_Window return Window_Id is (Focused);

   procedure Start is
   begin
      Stopped := False;
      A11y.Hosts.Start;
   end Start;

   procedure Stop is
   begin
      Stopped := True;
      Trees.Clear;
      Inputs.Clear;
      Waiting.Clear;
      Last_Publish.Clear;
      Handles.Clear;
      Spans.Clear;
      Focused := No_Window;
      A11y.Hosts.Stop;
   end Stop;

   --  Name each window to the host by its place among the application
   --  tree's windows, which shifts as windows come and go.
   procedure Attach_Windows is
      Top_Level : Positive := 1;
   begin
      for Part of Spans loop
         if Handles.Contains (Part.Window) then
            A11y.Hosts.Attach_Window (Handles.Element (Part.Window), Top_Level);
         end if;
         Top_Level := Top_Level + 1;
      end loop;
   end Attach_Windows;

   procedure Attach_Window (Window : Window_Id; Native : System.Address) is
   begin
      if not Stopped then
         Handles.Include (Window, Native);
         Attach_Windows;
      end if;
   end Attach_Window;

   --  Hand the windows' combined tree to the host, counted.
   procedure Publish_Combined is
      Windows  : Window_Tree_Vectors.Vector;
      Combined : A11y.Hosts.Tree;
   begin
      for Position in Trees.Iterate loop
         Windows.Append (Window_Tree'(Window => Window_Trees.Key (Position), Tree => Window_Trees.Element (Position)));
      end loop;
      Combine (Windows, Focused, Combined, Spans);
      Publish_Count := (if Publish_Count = Natural'Last then 0 else Publish_Count + 1);
      A11y.Hosts.Publish (Combined);
   end Publish_Combined;

   --  Whether the quiet interval has passed since Window's last publication.
   function Quiet_Passed (Window : Window_Id) return Boolean is
   begin
      return not Last_Publish.Contains (Window)
        or else Ada.Real_Time.Clock
                  >= Last_Publish.Element (Window) + Ada.Real_Time.To_Time_Span (Quiet_Publish_Interval);
   exception
      --  A time moved so late that the sum overflows has not passed.
      when Constraint_Error =>
         return False;
   end Quiet_Passed;

   procedure Publish_Nodes (Window : Window_Id; Nodes : Input) is
      First : constant Boolean := not Trees.Contains (Window);
   begin
      --  The same nodes make the same tree: nothing is built.
      if Stopped
        or else (not First and then Inputs.Contains (Window)
                 and then Same_Input (Inputs.Constant_Reference (Window), Nodes))
      then
         Waiting.Exclude (Window);
         return;
      end if;
      if not Publish_Due
          (First        => First,
           Listening    => A11y.Hosts.Listening and then not Listeners_Ignored,
           Quiet_Passed => Quiet_Passed (Window))
      then
         Waiting.Include (Window, Nodes);
         return;
      end if;
      Waiting.Exclude (Window);
      Last_Publish.Include (Window, Ada.Real_Time.Clock);
      Inputs.Include (Window, Nodes);
      declare
         Tree : constant A11y.Hosts.Tree := Tree_Of (Nodes.Nodes, Nodes.Details);
      begin
         --  An unchanged tree costs no combining, no host diff and no attach.
         if not First and then Same_Tree (Trees.Constant_Reference (Window), Tree) then
            return;
         end if;
         Trees.Include (Window, Tree);
      end;
      --  The host registers the application from its first tree: only then
      --  is there a root to register.
      Publish_Combined;
      --  The windows' order, which their attachment follows, changes only
      --  when one comes or goes.
      if First then
         Attach_Windows;
      end if;
   end Publish_Nodes;

   procedure Publish (Window : Window_Id; Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector) is
   begin
      Publish_Nodes (Window, (Nodes => Nodes, Details => Guikit.Draw.Accessibility_Detail_Vectors.Empty_Vector));
   end Publish;

   procedure Publish
     (Window  : Window_Id;
      Nodes   : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Details : Guikit.Draw.Accessibility_Detail_Vectors.Vector) is
   begin
      Publish_Nodes (Window, (Nodes => Nodes, Details => Details));
   end Publish;

   procedure Announce (Message : String; Assertive : Boolean := False) is
   begin
      if not Stopped then
         A11y.Hosts.Announce (Message, (if Assertive then A11y.Hosts.Assertive else A11y.Hosts.Polite));
      end if;
   end Announce;

   procedure Service is
   begin
      A11y.Hosts.Service;
      --  What waited for the quiet interval, or for an assistive technology
      --  that has just started listening, goes out now, without waiting for
      --  its window to draw again.
      if not Waiting.Is_Empty then
         declare
            Due : constant Window_Nodes.Map := Waiting;
         begin
            for Position in Due.Iterate loop
               Publish_Nodes (Window_Nodes.Key (Position), Window_Nodes.Element (Position));
            end loop;
         end;
      end if;
   end Service;

   procedure Forget (Window : Window_Id) is
   begin
      Handles.Exclude (Window);
      Last_Publish.Exclude (Window);
      Inputs.Exclude (Window);
      Waiting.Exclude (Window);
      if Trees.Contains (Window) then
         Trees.Delete (Window);
         if Focused = Window then
            Focused := No_Window;
         end if;
         if not Trees.Is_Empty then
            Publish_Combined;
            Attach_Windows;
         else
            --  The last window closed: unregister now, so the screen reader
            --  is not left reading it (a new window's first tree registers
            --  again).
            Spans.Clear;
            A11y.Hosts.Stop;
         end if;
      end if;
   end Forget;

   procedure Set_Active (Window : Window_Id) is
   begin
      if not Stopped and then Window /= Focused then
         if Focused /= No_Window then
            A11y.Hosts.Set_Active (False);
         end if;
         Focused := Window;
         if not Trees.Is_Empty then
            Publish_Combined;
         end if;
         if Window /= No_Window then
            A11y.Hosts.Set_Active (True);
         end if;
      end if;
   end Set_Active;

   function Next_Request (Window : out Window_Id; Item : out A11y.Hosts.Request) return Boolean is
      Local : Natural;
   begin
      Window := No_Window;
      while A11y.Hosts.Next_Request (Item) loop
         Locate (Spans, Item.Node, Window, Local);
         if Window /= No_Window then
            Item.Node := Local;
            return True;
         end if;
      end loop;
      return False;
   end Next_Request;

   function Next_Text_Request (Window : out Window_Id; Item : out A11y.Hosts.Text_Request) return Boolean is
      Local : Natural;
   begin
      Window := No_Window;
      while A11y.Hosts.Next_Text_Request (Item) loop
         Locate (Spans, Item.Node, Window, Local);
         if Window /= No_Window then
            Item.Node := Local;
            return True;
         end if;
      end loop;
      return False;
   end Next_Text_Request;

end Guikit.Accessibility.Session;
