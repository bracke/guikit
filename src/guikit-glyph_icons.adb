package body Guikit.Glyph_Icons is

   function Id (Kind : Glyph_Kind) return String is
     (case Kind is
         when Menu         => "toolbar-menu",
         when Home         => "toolbar-home",
         when Back         => "toolbar-back",
         when Forward      => "toolbar-forward",
         when Parent       => "toolbar-parent",
         when Down         => "toolbar-down",
         when Create       => "toolbar-create",
         when Delete       => "toolbar-delete",
         when View_Small   => "view-small",
         when View_Large   => "view-large",
         when View_Details => "view-details",
         when Open         => "toolbar-open",
         when New_Document => "toolbar-new",
         when Reload       => "toolbar-reload",
         when Save         => "toolbar-save",
         when Extract      => "toolbar-extract",
         when Verify       => "toolbar-verify",
         when Side_Panel   => "toolbar-side-panel",
         when Open_Outside => "toolbar-open-outside",
         when Full_Screen  => "toolbar-full-screen",
         when Full_Size    => "toolbar-full-size",
         when Print        => "toolbar-print",
         when Undo         => "toolbar-undo",
         when Whitespace   => "toolbar-whitespace",
         when Tree         => "toolbar-tree",
         when Search_Options => "toolbar-search-options",
         when Keep         => "toolbar-keep",
         when Reset        => "toolbar-reset");

   function Definition
     (Icon_Id  : String;
      Producer : String := "")
      return String
   is
      LF : constant String := [1 => ASCII.LF];

      --  One line of the definition.
      function L (Line : String) return String is (Line & LF);

      Header : constant String :=
        L (Producer & Guikit.Draw.Icon_Format_Name) & L ("name=" & Icon_Id) & L ("grid=64");
   begin
      if Icon_Id = "toolbar-menu" then
         return Header
           & L ("rect=10,16,44,5,border")
           & L ("rect=10,30,44,5,border")
           & L ("rect=10,44,44,5,border");
      elsif Icon_Id = "toolbar-home" then
         return Header
           & L ("tri=32,12,10,32,10,39,border")
           & L ("tri=32,12,10,39,32,19,border")
           & L ("tri=32,12,54,32,54,39,border")
           & L ("tri=32,12,54,39,32,19,border")
           & L ("rect=16,31,5,21,border")
           & L ("rect=43,31,5,21,border")
           & L ("rect=16,47,32,5,border")
           & L ("rect=28,37,8,10,border");
      elsif Icon_Id = "toolbar-back" then
         return Header
           & L ("rect=14,29,40,6,border")
           & L ("tri=10,32,26,16,30,20,border")
           & L ("tri=10,32,30,20,14,36,border")
           & L ("tri=10,32,26,48,30,44,border")
           & L ("tri=10,32,30,44,14,28,border");
      elsif Icon_Id = "toolbar-forward" then
         return Header
           & L ("rect=10,29,40,6,border")
           & L ("tri=54,32,38,16,34,20,border")
           & L ("tri=54,32,34,20,50,36,border")
           & L ("tri=54,32,38,48,34,44,border")
           & L ("tri=54,32,34,44,50,28,border");
      elsif Icon_Id = "toolbar-parent" then
         return Header
           & L ("rect=29,14,6,40,border")
           & L ("tri=32,10,16,26,20,30,border")
           & L ("tri=32,10,20,30,36,14,border")
           & L ("tri=32,10,48,26,44,30,border")
           & L ("tri=32,10,44,30,28,14,border");
      elsif Icon_Id = "toolbar-down" then
         return Header
           & L ("rect=29,10,6,40,border")
           & L ("tri=32,54,16,38,20,34,border")
           & L ("tri=32,54,20,34,36,50,border")
           & L ("tri=32,54,48,38,44,34,border")
           & L ("tri=32,54,44,34,28,50,border");
      elsif Icon_Id = "view-small" then
         --  The large view's grid with smaller and more squares: three by
         --  three, where that one has two by two.
         return Header
           & L ("rect=10,10,10,10,border")
           & L ("rect=27,10,10,10,border")
           & L ("rect=44,10,10,10,border")
           & L ("rect=10,27,10,10,border")
           & L ("rect=27,27,10,10,border")
           & L ("rect=44,27,10,10,border")
           & L ("rect=10,44,10,10,border")
           & L ("rect=27,44,10,10,border")
           & L ("rect=44,44,10,10,border");
      elsif Icon_Id = "view-large" then
         return Header
           & L ("rect=10,10,18,18,border")
           & L ("rect=36,10,18,18,border")
           & L ("rect=10,36,18,18,border")
           & L ("rect=36,36,18,18,border");
      elsif Icon_Id = "view-details" then
         --  Rows, each a small icon and its line of text.
         return Header
           & L ("rect=8,12,8,8,border")
           & L ("rect=22,13,34,6,border")
           & L ("rect=8,28,8,8,border")
           & L ("rect=22,29,34,6,border")
           & L ("rect=8,44,8,8,border")
           & L ("rect=22,45,34,6,border");
      elsif Icon_Id = "toolbar-create" then
         return Header
           & L ("rect=29,12,6,40,border")
           & L ("rect=12,29,40,6,border");
      elsif Icon_Id = "toolbar-delete" then
         return Header
           & L ("rect=13,18,38,5,border")
           & L ("rect=26,12,12,4,border")
           & L ("rect=26,12,4,6,border")
           & L ("rect=34,12,4,6,border")
           & L ("rect=17,23,5,29,border")
           & L ("rect=42,23,5,29,border")
           & L ("rect=17,47,30,5,border")
           & L ("rect=27,28,4,15,border")
           & L ("rect=33,28,4,15,border");
      elsif Icon_Id = "toolbar-open" then
         --  A folder's outline, its tab at the top left.
         return Header
           & L ("rect=8,12,20,5,border")
           & L ("rect=8,12,5,40,border")
           & L ("rect=8,21,48,5,border")
           & L ("rect=51,21,5,31,border")
           & L ("rect=8,47,48,5,border");
      elsif Icon_Id = "toolbar-new" then
         --  A page's outline with a folded corner, and a plus on it.
         return Header
           & L ("rect=14,8,5,48,border")
           & L ("rect=14,8,24,5,border")
           & L ("tri=38,8,50,20,46,24,border")
           & L ("tri=38,8,46,24,34,12,border")
           & L ("rect=45,20,5,36,border")
           & L ("rect=14,51,36,5,border")
           & L ("rect=30,27,4,18,border")
           & L ("rect=23,34,18,4,border");
      elsif Icon_Id = "toolbar-reload" then
         --  An open loop that ends in an arrowhead.
         return Header
           & L ("rect=12,16,28,5,border")
           & L ("rect=12,16,5,34,border")
           & L ("rect=12,45,40,5,border")
           & L ("rect=47,32,5,18,border")
           & L ("tri=38,8,38,29,54,18,border");
      elsif Icon_Id = "toolbar-save" then
         --  A disk: its outline, the shutter at the top, the label below.
         return Header
           & L ("rect=10,10,44,5,border")
           & L ("rect=10,10,5,44,border")
           & L ("rect=49,10,5,44,border")
           & L ("rect=10,49,44,5,border")
           & L ("rect=22,10,20,14,border")
           & L ("rect=20,34,24,4,border")
           & L ("rect=20,34,4,15,border")
           & L ("rect=40,34,4,15,border");
      elsif Icon_Id = "toolbar-extract" then
         --  An arrow rising out of an open box.
         return Header
           & L ("rect=29,18,6,26,border")
           & L ("tri=18,22,46,22,32,6,border")
           & L ("rect=10,38,5,18,border")
           & L ("rect=49,38,5,18,border")
           & L ("rect=10,51,44,5,border");
      elsif Icon_Id = "toolbar-verify" then
         --  A check mark. (A definition holds at least one rectangle: the
         --  mark's knee is one.)
         return Header
           & L ("rect=22,42,5,5,border")
           & L ("tri=10,34,15,29,29,43,border")
           & L ("tri=10,34,29,43,24,48,border")
           & L ("tri=21,45,27,51,55,21,border")
           & L ("tri=21,45,55,21,49,15,border");
      elsif Icon_Id = "toolbar-side-panel" then
         --  A window's outline with its right-hand pane filled.
         return Header
           & L ("rect=8,12,48,5,border")
           & L ("rect=8,47,48,5,border")
           & L ("rect=8,12,5,40,border")
           & L ("rect=36,12,20,40,border");
      elsif Icon_Id = "toolbar-tree" then
         --  A folder and the two in it, joined as a tree's rows are.
         return Header
           & L ("rect=10,12,20,10,border")
           & L ("rect=17,22,5,27,border")
           & L ("rect=22,29,11,5,border")
           & L ("rect=22,44,11,5,border")
           & L ("rect=33,27,21,10,border")
           & L ("rect=33,42,21,10,border");
      elsif Icon_Id = "toolbar-open-outside" then
         --  A box open at its top right corner, and an arrow leaving by it.
         return Header
           & L ("rect=12,18,18,5,border")
           & L ("rect=12,18,5,34,border")
           & L ("rect=12,47,34,5,border")
           & L ("rect=41,34,5,18,border")
           & L ("rect=36,12,16,5,border")
           & L ("rect=47,12,5,16,border")
           & L ("tri=48,12,52,16,30,38,border")
           & L ("tri=48,12,30,38,26,34,border");
      elsif Icon_Id = "toolbar-full-screen" then
         --  The four corners of a screen.
         return Header
           & L ("rect=12,12,14,5,border")
           & L ("rect=12,12,5,14,border")
           & L ("rect=38,12,14,5,border")
           & L ("rect=47,12,5,14,border")
           & L ("rect=12,47,14,5,border")
           & L ("rect=12,38,5,14,border")
           & L ("rect=38,47,14,5,border")
           & L ("rect=47,38,5,14,border");
      elsif Icon_Id = "toolbar-full-size" then
         --  One to one.
         return Header
           & L ("rect=16,14,5,36,border")
           & L ("rect=10,18,6,5,border")
           & L ("rect=30,24,5,5,border")
           & L ("rect=30,38,5,5,border")
           & L ("rect=48,14,5,36,border")
           & L ("rect=42,18,6,5,border");
      elsif Icon_Id = "toolbar-search-options" then
         --  Three sliders, their knobs apart.
         return Header
           & L ("rect=10,16,44,5,border")
           & L ("rect=18,11,7,15,border")
           & L ("rect=10,30,44,5,border")
           & L ("rect=38,25,7,15,border")
           & L ("rect=10,44,44,5,border")
           & L ("rect=26,39,7,15,border");
      elsif Icon_Id = "toolbar-print" then
         --  A printer: a sheet going in at the top, one coming out below.
         return Header
           & L ("rect=20,12,24,5,border")
           & L ("rect=20,12,5,14,border")
           & L ("rect=39,12,5,14,border")
           & L ("rect=10,24,44,5,border")
           & L ("rect=10,24,5,22,border")
           & L ("rect=49,24,5,22,border")
           & L ("rect=10,41,10,5,border")
           & L ("rect=44,41,10,5,border")
           & L ("rect=20,34,24,5,border")
           & L ("rect=20,34,5,18,border")
           & L ("rect=39,34,5,18,border")
           & L ("rect=20,47,24,5,border");
      elsif Icon_Id = "toolbar-undo" then
         --  An arrow going back to the left, its shaft turning round below.
         return Header
           & L ("tri=26,8,26,34,10,21,border")
           & L ("rect=26,18,16,6,border")
           & L ("tri=42,18,54,30,48,31,border")
           & L ("tri=42,18,48,31,42,24,border")
           & L ("rect=48,30,6,10,border")
           & L ("tri=54,40,42,52,42,46,border")
           & L ("tri=54,40,42,46,48,39,border")
           & L ("rect=18,46,24,6,border");
      elsif Icon_Id = "toolbar-whitespace" then
         --  The gap between two words: a double arrow from one to the other.
         return Header
           & L ("rect=10,10,6,44,border")
           & L ("rect=48,10,6,44,border")
           & L ("rect=26,29,12,6,border")
           & L ("tri=18,32,28,22,28,42,border")
           & L ("tri=46,32,36,22,36,42,border");
      elsif Icon_Id = "toolbar-keep" then
         --  An arrow going down into an open box.
         return Header
           & L ("rect=29,8,6,22,border")
           & L ("tri=18,26,46,26,32,43,border")
           & L ("rect=10,37,5,18,border")
           & L ("rect=49,37,5,18,border")
           & L ("rect=10,50,44,5,border");
      elsif Icon_Id = "toolbar-reset" then
         --  A ring open at the left, an arrowhead turning it back. (The
         --  rectangle a definition needs lies in the ring's foot.)
         return Header
           & L ("rect=31,50,6,4,border")
           & L ("tri=23,17,30,14,31,19,border")
           & L ("tri=23,17,31,19,26,21,border")
           & L ("tri=30,14,38,14,37,19,border")
           & L ("tri=30,14,37,19,31,19,border")
           & L ("tri=38,14,45,16,42,21,border")
           & L ("tri=38,14,42,21,37,19,border")
           & L ("tri=45,16,50,21,46,25,border")
           & L ("tri=45,16,46,25,42,21,border")
           & L ("tri=50,21,54,28,49,29,border")
           & L ("tri=50,21,49,29,46,25,border")
           & L ("tri=54,28,55,35,49,35,border")
           & L ("tri=54,28,49,35,49,29,border")
           & L ("tri=55,35,53,43,48,41,border")
           & L ("tri=55,35,48,41,49,35,border")
           & L ("tri=53,43,48,49,45,45,border")
           & L ("tri=53,43,45,45,48,41,border")
           & L ("tri=48,49,42,53,40,48,border")
           & L ("tri=48,49,40,48,45,45,border")
           & L ("tri=42,53,35,55,35,49,border")
           & L ("tri=42,53,35,49,40,48,border")
           & L ("tri=35,55,27,53,29,49,border")
           & L ("tri=35,55,29,49,35,49,border")
           & L ("tri=27,53,21,50,24,46,border")
           & L ("tri=27,53,24,46,29,49,border")
           & L ("tri=21,50,16,44,21,41,border")
           & L ("tri=21,50,21,41,24,46,border")
           & L ("tri=16,44,14,37,19,36,border")
           & L ("tri=16,44,19,36,21,41,border")
           & L ("tri=10,28,19,9,30,28,border");
      else
         return "";
      end if;
   end Definition;

   procedure Draw
     (Triangles   : in out Guikit.Draw.Triangle_Command_Vectors.Vector;
      Clip_Width  : Natural;
      Clip_Height : Natural;
      Kind        : Glyph_Kind;
      X           : Natural;
      Y           : Natural;
      Size        : Natural;
      Color       : Guikit.Draw.Render_Color := Guikit.Draw.Text_Color)
   is
      use Guikit.Draw;

      Asset : constant Icon_Asset := Parse_Icon_Asset (Definition (Id (Kind)));

      function PX (G : Natural) return Float is (Float (X) + Float (Size) * Float (G) / Float (Asset.Grid));
      function PY (G : Natural) return Float is (Float (Y) + Float (Size) * Float (G) / Float (Asset.Grid));

      procedure Add (X1, Y1, X2, Y2, X3, Y3 : Float) is
      begin
         Triangles.Append
           (Triangle_Command'(X1 => X1, Y1 => Y1, X2 => X2, Y2 => Y2, X3 => X3, Y3 => Y3, Color => Color));
      end Add;
   begin
      if not Asset.Valid or else Size = 0 or else Size > 4096
        or else X > Clip_Width or else Y > Clip_Height
        or else X + Size > Clip_Width or else Y + Size > Clip_Height
      then
         return;
      end if;

      --  A rectangle is two triangles, so its edges land as precisely as a
      --  triangle's and do not snap to whole pixels.
      for Rect of Asset.Rectangles loop
         declare
            X1 : constant Float := PX (Rect.Grid_X);
            Y1 : constant Float := PY (Rect.Grid_Y);
            X2 : constant Float := PX (Rect.Grid_X + Rect.Grid_W);
            Y2 : constant Float := PY (Rect.Grid_Y + Rect.Grid_H);
         begin
            Add (X1, Y1, X2, Y1, X2, Y2);
            Add (X1, Y1, X2, Y2, X1, Y2);
         end;
      end loop;
      for Tri of Asset.Triangles loop
         Add (PX (Tri.X1), PY (Tri.Y1), PX (Tri.X2), PY (Tri.Y2), PX (Tri.X3), PY (Tri.Y3));
      end loop;
   end Draw;

end Guikit.Glyph_Icons;
