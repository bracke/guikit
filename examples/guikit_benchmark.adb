with Ada.Real_Time; use Ada.Real_Time;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;
with Guikit.Draw; use Guikit.Draw;
with Guikit.Palette;
with Guikit.Segmented;
with Guikit.Shared_Bytes;
with Guikit.Text_Preview;
with Guikit.Vulkan;

--  Report wall time per operation, with a warmup and a result check.
procedure Guikit_Benchmark is
   package SG renames Guikit.Segmented;
   package P renames Guikit.Palette;
   Items : P.Item_Vectors.Vector;
   Segments : SG.Segment_Vectors.Vector;
   Icons : Icon_Command_Vectors.Vector;
   Rects : Rectangle_Command_Vectors.Vector;
   Text : Text_Command_Vectors.Vector;
   Tips : Tooltip_Command_Vectors.Vector;
   Nodes : Accessibility_Node_Vectors.Vector;

   procedure Measure (Label : String; Runs : Positive; Work : not null access procedure) is
      Start : Time;
   begin
      Work.all;
      Start := Clock;
      for I in 1 .. Runs loop
         Work.all;
      end loop;
      Ada.Text_IO.Put_Line (Label & Duration'Image (To_Duration (Clock - Start) / Runs) & " s/op");
   end Measure;

   procedure Draw_Segments is
   begin
      Rects.Clear;
      Text.Clear;
      Tips.Clear;
      Nodes.Clear;
      SG.Build_Frame (Segments, 1, 0, 0, 4096, 20, 4096, 20, 20, -1, -1, -1, Rects, Text, Tips, Nodes);
      if Nodes.Last_Index /= Segments.Last_Index then
         raise Program_Error;
      end if;
   end Draw_Segments;

   procedure Search_List is
   begin
      if P.Search ("entry", Items).Last_Index /= Items.Last_Index then
         raise Program_Error;
      end if;
   end Search_List;

   function Line (Index : Positive) return String is
     (if Index = 1 then [1 .. 1_000_000 => 'a', 1_000_001 => 'b'] else "");

   procedure Search_Text is
   begin
      if Guikit.Text_Preview.Find (1, Line'Access, "aaaaaab").Last_Index /= 1 then
         raise Program_Error;
      end if;
   end Search_Text;

   procedure Submit_Icons is
      Batch : constant Guikit.Vulkan.Submission_Batch :=
        Guikit.Vulkan.Build_Submission ([], [], Icons, [], (Width => 4096, Height => 128, others => <>),
                                        Theme_Dark, (others => <>));
   begin
      if Batch.Icon_Quad_Count /= Icons.Last_Index then
         raise Program_Error;
      end if;
   end Submit_Icons;

   procedure New_Atlas is
   begin
      Icons (1).Thumbnail_Pixels := Guikit.Shared_Bytes.To_Shared (Byte_Vectors.To_Vector (255, 16_384));
      Submit_Icons;
   end New_Atlas;
begin
   for I in 1 .. 10_000 loop
      Items.Append (P.Item'(Id => I, Label => To_Unbounded_String ("Entry" & I'Image), others => <>));
   end loop;
   Measure ("Rank 10000 entries", 5, Search_List'Access);
   Measure ("Search 1 MB line", 5, Search_Text'Access);
   for I in 1 .. 1024 loop
      Segments.Append (SG.Segment'(Label => To_Unbounded_String ("Cell" & I'Image), others => <>));
      if I in 128 | 512 | 1024 then
         Measure ("Draw" & I'Image & " segments", 30, Draw_Segments'Access);
      end if;
   end loop;
   for I in 1 .. 64 loop
      Icons.Append
        (Icon_Command'(X => (I - 1) * 64, Size => 64, Thumbnail_Width => 64, Thumbnail_Height => 64,
                       Thumbnail_Pixels => Guikit.Shared_Bytes.To_Shared (Byte_Vectors.To_Vector (255, 16_384)),
                       others => <>));
   end loop;
   Measure ("Build 64-tile atlas", 5, New_Atlas'Access);
   Measure ("Reuse 64-tile atlas", 30, Submit_Icons'Access);
end Guikit_Benchmark;
