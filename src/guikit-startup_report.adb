with Ada.Calendar;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Guikit.Error_Log;

package body Guikit.Startup_Report is

   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Guikit.Vulkan.Vulkan_Status;

   --  Elaborated with the rest of guikit, before the main program runs.
   Started : constant Ada.Calendar.Time := Ada.Calendar.Clock;

   type Status_Counts is array (Guikit.Vulkan.Vulkan_Status) of Natural;

   --  Everything below is touched from the main loop only, but a lock
   --  costs nothing at this rate and keeps a second window's task honest.
   protected State is
      procedure Add_Mark (Phase : String);
      procedure Note_Frame
        (Renderer : Guikit.Vulkan.Vulkan_Renderer;
         Status   : Guikit.Vulkan.Vulkan_Status;
         Report   : out Unbounded_String);
   private
      Marks        : Unbounded_String;
      First_Try    : Ada.Calendar.Time := Started;
      Tried        : Boolean := False;
      Drawn        : Boolean := False;
      Stall_Done   : Boolean := False;
      Counts       : Status_Counts := [others => 0];
   end State;

   function Seconds (Since : Duration) return String is
      Tenths : constant Natural := Natural (Since * 10);
   begin
      return Ada.Strings.Fixed.Trim (Natural'Image (Tenths / 10), Ada.Strings.Left)
        & "." & Ada.Strings.Fixed.Trim (Natural'Image (Tenths mod 10), Ada.Strings.Left) & " s";
   end Seconds;

   function Image (Value : Long_Long_Integer) return String is
     (Ada.Strings.Fixed.Trim (Long_Long_Integer'Image (Value), Ada.Strings.Left));

   function Describe (Renderer : Guikit.Vulkan.Vulkan_Renderer) return String is
      D : constant Guikit.Vulkan.Renderer_Diagnostics := Guikit.Vulkan.Diagnostics (Renderer);
      function Yes (Flag : Boolean) return String is (if Flag then "yes" else "no");
   begin
      return "device """ & Guikit.Vulkan.Device_Name (Renderer) & """ of "
        & Image (Long_Long_Integer (D.Physical_Device_Count))
        & "; last " & Guikit.Vulkan.Vulkan_Status'Image (D.Last_Status)
        & " (VkResult " & Image (Long_Long_Integer (D.Last_Vk_Result)) & ")"
        & "; frame " & Image (Long_Long_Integer (D.Frame_Width)) & "x" & Image (Long_Long_Integer (D.Frame_Height))
        & ", pending " & Image (Long_Long_Integer (D.Pending_Frame_Width)) & "x"
        & Image (Long_Long_Integer (D.Pending_Frame_Height))
        & "; presented " & Image (Long_Long_Integer (D.Presented_Frames))
        & ", skipped " & Image (Long_Long_Integer (D.Skipped_Frames))
        & ", failed " & Image (Long_Long_Integer (D.Failed_Frames))
        & "; ready: device " & Yes (D.Device_Ready) & ", surface " & Yes (D.Surface_Ready)
        & ", swapchain " & Yes (D.Swapchain_Ready) & ", targets " & Yes (D.Render_Targets_Ready)
        & ", pipeline " & Yes (D.Pipeline_Ready) & ", commands " & Yes (D.Commands_Ready)
        & ", sync " & Yes (D.Sync_Ready);
   end Describe;

   protected body State is

      procedure Add_Mark (Phase : String) is
      begin
         Append (Marks, ASCII.LF & "  " & Seconds (Ada.Calendar.Clock - Started) & "  " & Phase);
      end Add_Mark;

      procedure Note_Frame
        (Renderer : Guikit.Vulkan.Vulkan_Renderer;
         Status   : Guikit.Vulkan.Vulkan_Status;
         Report   : out Unbounded_String)
      is
         Now : constant Ada.Calendar.Time := Ada.Calendar.Clock;

         function Outcomes return String is
            Text : Unbounded_String;
         begin
            for Kind in Counts'Range loop
               if Counts (Kind) > 0 then
                  Append (Text, (if Length (Text) = 0 then "" else ", ")
                          & Guikit.Vulkan.Vulkan_Status'Image (Kind) & " x"
                          & Image (Long_Long_Integer (Counts (Kind))));
               end if;
            end loop;
            return To_String (Text);
         end Outcomes;

         function Body_Text return String is
           ("Start-up phases:" & To_String (Marks)
            & ASCII.LF & "  Frame outcomes: " & Outcomes
            & ASCII.LF & "  Renderer: " & Describe (Renderer));
      begin
         Report := Null_Unbounded_String;
         if Drawn then
            return;
         end if;
         if not Tried then
            Tried := True;
            First_Try := Now;
            Append (Marks, ASCII.LF & "  " & Seconds (Now - Started) & "  first frame tried");
         end if;
         if Counts (Status) < Natural'Last then
            Counts (Status) := Counts (Status) + 1;
         end if;

         if Status = Guikit.Vulkan.Vulkan_Presented then
            Drawn := True;
            if Now - Started > Duration (Slow_Seconds) or else Stall_Done then
               Report := To_Unbounded_String
                 ("Slow start: the first frame was drawn " & Seconds (Now - Started)
                  & " after start. " & Body_Text);
            end if;
         elsif not Stall_Done and then Now - First_Try > Duration (Stalled_Seconds) then
            Stall_Done := True;
            Report := To_Unbounded_String
              ("No frame drawn " & Seconds (Now - First_Try) & " after the first try. " & Body_Text);
         end if;
      end Note_Frame;

   end State;

   procedure Mark (Phase : String) is
   begin
      State.Add_Mark (Phase);
   end Mark;

   procedure Frame
     (Renderer : Guikit.Vulkan.Vulkan_Renderer;
      Status   : Guikit.Vulkan.Vulkan_Status)
   is
      Report : Unbounded_String;
   begin
      State.Note_Frame (Renderer, Status, Report);
      if Length (Report) > 0 then
         Guikit.Error_Log.Write (To_String (Report));
      end if;
   end Frame;

end Guikit.Startup_Report;
