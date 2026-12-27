with Ada.Strings.Unbounded;
with Interfaces;
with System;

with Ada.Containers.Vectors;

with Glfw.Windows;
with Vk;

with Guikit.Draw;
with Guikit.Frame_Analysis;
with Guikit.Shared_Bytes;

--  Vulkan renderer lifecycle backed by df_vulkan.
package Guikit.Vulkan is
   use type Interfaces.Unsigned_8;

   type Vulkan_Status is
     (Vulkan_Not_Initialized,
      Vulkan_Ready,
      Vulkan_Instance_Create_Failed,
      Vulkan_Device_Create_Failed,
      Vulkan_Surface_Unsupported,
      Vulkan_Surface_Create_Failed,
      Vulkan_Surface_Ready,
      Vulkan_Swapchain_Ready,
      Vulkan_Swapchain_Recreate_Needed,
      Vulkan_Swapchain_Create_Failed,
      Vulkan_Swapchain_Image_Query_Failed,
      Vulkan_Render_Target_Create_Failed,
      Vulkan_Command_Create_Failed,
      Vulkan_Command_Record_Failed,
      Vulkan_Pipeline_Create_Failed,
      Vulkan_Vertex_Buffer_Create_Failed,
      Vulkan_Atlas_Texture_Create_Failed,
      Vulkan_Descriptor_Create_Failed,
      Vulkan_Sync_Create_Failed,
      Vulkan_Submit_Failed,
      Vulkan_Presented,
      Vulkan_Present_Skipped,
      Vulkan_Present_Failed);

   type Vulkan_Renderer is private;

   type Texture_Source is
     (Texture_None,
      Texture_Text_Atlas,
      Texture_Icon_Atlas);

   type Atlas_Texture_Format is
     (Atlas_Texture_None,
      Atlas_Texture_R8,
      Atlas_Texture_RGBA8);

   type Vertex is record
      X       : Float := 0.0;
      Y       : Float := 0.0;
      U       : Float := 0.0;
      V       : Float := 0.0;
      Color   : Guikit.Draw.Render_Color := Guikit.Draw.Canvas_Color;
      Textured : Boolean := False;
      Texture : Texture_Source := Texture_None;
   end record;

   package Vertex_Vectors is new Ada.Containers.Vectors
     (Index_Type   => Positive,
      Element_Type => Vertex);

   --  An image frame is all or nothing. Image_Ready means all visible
   --  images fit without resampling the source texture. On either failure
   --  no partial batch is returned and Present refuses the frame.
   type Image_Status is (No_Images, Image_Ready, Invalid_Image, Image_Budget_Exceeded);

   type Submission_Batch is record
      Images                 : Image_Status := No_Images;
      Vertices               : Vertex_Vectors.Vector;
      Palette_Theme          : Guikit.Draw.Theme_Kind := Guikit.Draw.Theme_Dark;
      Rectangle_Vertex_Count : Natural := 0;
      Triangle_Vertex_Count  : Natural := 0;
      Icon_Vertex_Count      : Natural := 0;
      Icon_Quad_Count        : Natural := 0;
      Glyph_Vertex_Count     : Natural := 0;
      Overlay_Vertex_Count   : Natural := 0;
      Width                  : Natural := 0;
      Height                 : Natural := 0;
      Atlas_Width            : Natural := 0;
      Atlas_Height           : Natural := 0;
      Atlas_Pixels           : System.Address := System.Null_Address;
      Atlas_Bytes            : Natural := 0;
      Atlas_Dirty            : Boolean := False;
      --  Guikit.Draw.Text_Render_Result.Atlas_Version of the glyphs drawn.
      Atlas_Version          : Natural := 0;
      Text_Atlas_Used        : Boolean := False;
      Texture_Count          : Natural := 0;
      Uses_Separate_Text_And_Icon_Textures : Boolean := False;
      Icon_Texture_Format    : Atlas_Texture_Format := Atlas_Texture_None;
      Icon_Atlas_Width       : Natural := 0;
      Icon_Atlas_Height      : Natural := 0;
      Icon_Atlas_Channels    : Natural := 0;
      --  Shared, not copied: an atlas reused from frame to frame (and between
      --  windows) is one buffer.
      Icon_Atlas_Pixels      : Guikit.Shared_Bytes.Bytes;
      Icon_Atlas_Bytes       : Natural := 0;
      Icon_Atlas_Dirty       : Boolean := False;
      --  What the icon atlas holds -- each tile's identity and place -- so
      --  an atlas a renderer already has is neither rebuilt nor uploaded.
      Icon_Atlas_Signature   : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   --  Return the Vulkan upload texture format required by Batch's icon atlas.
   --
   --  @param Batch Submission batch to inspect.
   --  @return Texture format required by the icon atlas upload, or none.
   function Icon_Upload_Texture_Format
     (Batch : Submission_Batch)
      return Atlas_Texture_Format;

   type Renderer_Diagnostics is record
      Device_Ready          : Boolean := False;
      Surface_Ready         : Boolean := False;
      Swapchain_Ready       : Boolean := False;
      Swapchain_Recreate    : Boolean := False;
      Render_Targets_Ready  : Boolean := False;
      Commands_Ready        : Boolean := False;
      Sync_Ready            : Boolean := False;
      Pipeline_Ready        : Boolean := False;
      Descriptor_Ready      : Boolean := False;
      Texture_Binding_Count : Natural := 0;
      --  Both descriptor bindings name their own atlas's live view: the
      --  icon binding is not falling back to the text atlas.
      Mixed_Texture_Bindings_Ready : Boolean := False;
      Vertex_Buffer_Ready   : Boolean := False;
      Atlas_Texture_Ready   : Boolean := False;
      Icon_Atlas_Texture_Ready : Boolean := False;
      --  The last frame's icon atlas could not be uploaded
      --  (Vulkan_Atlas_Texture_Create_Failed for the icons alone): the frame
      --  was drawn without its icons rather than given up.
      Icon_Atlas_Upload_Failed : Boolean := False;
      Presented_Frames      : Natural := 0;
      Skipped_Frames        : Natural := 0;
      Failed_Frames         : Natural := 0;
      Last_Vertex_Count     : Natural := 0;
      Last_Texture_Count    : Natural := 0;
      Last_Used_Mixed_Textures : Boolean := False;
      Framebuffer_Readback_Enabled : Boolean := False;
      Framebuffer_Readback_Ready : Boolean := False;
      Last_Framebuffer_Hash : Interfaces.Unsigned_32 := 0;
      Last_Framebuffer_Bytes : Natural := 0;
      --  Frames submitted so far, and which of them the last readback read:
      --  the readback trails its frame, so a caller that must judge a frame
      --  it drew waits until Last_Framebuffer_Frame passes the count it saw
      --  before drawing.
      Submitted_Frames      : Natural := 0;
      Last_Framebuffer_Frame : Natural := 0;
      Framebuffer_Analysis  : Guikit.Frame_Analysis.Frame_Metrics;
      Framebuffer_Passed    : Boolean := False;
      Frame_Width           : Natural := 0;
      Frame_Height          : Natural := 0;
      Pending_Frame_Width   : Natural := 0;
      Pending_Frame_Height  : Natural := 0;
      Last_Status           : Vulkan_Status := Vulkan_Not_Initialized;
      Last_Vk_Result        : Interfaces.Integer_32 := 0;
      Physical_Device_Count : Interfaces.Unsigned_32 := 0;
   end record;

   --  Set the GLFW window-creation hints for a Vulkan window: request no client
   --  API (GLFW_NO_API, since Vulkan owns the surface) and the given resizable /
   --  initially-visible states. Call after Glfw.Init and before creating the
   --  window. Centralizes the raw GLFW_CLIENT_API hint value so consumers need
   --  not hard-code it.
   --
   --  @param Resizable Whether the created window may be resized.
   --  @param Visible Whether the window is shown on creation.
   procedure Configure_Window_Hints
     (Resizable : Boolean := True;
      Visible   : Boolean := False);

   --  Process the pending window/input events without blocking (glfwPollEvents).
   procedure Poll_Events;

   --  Block until an event arrives or Timeout elapses (glfwWaitEventsTimeout),
   --  so an idle app does not spin. A zero timeout returns immediately.
   --
   --  @param Timeout Maximum time to wait for an event.
   procedure Wait_For_Events (Timeout : Duration);

   --  Initialize Vulkan instance and logical device state.
   --
   --  @param Renderer Renderer state to initialize.
   --  @return Vulkan initialization status.
   function Initialize
     (Renderer : in out Vulkan_Renderer)
      return Vulkan_Status;

   --  Release Vulkan resources held by Renderer.
   --
   --  @param Renderer Renderer state to shut down.
   procedure Shutdown
     (Renderer : in out Vulkan_Renderer);

   --  Return whether Renderer has a live Vulkan device.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return True when Renderer can accept frame submission.
   function Ready
     (Renderer : Vulkan_Renderer)
      return Boolean;

   --  Return the last initialization status.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return Last Vulkan status stored on Renderer.
   function Status
     (Renderer : Vulkan_Renderer)
      return Vulkan_Status;

   --  How strongly Initialize prefers a device to draw on, higher first: a
   --  separate graphics card, then built-in graphics, then a virtual GPU or
   --  an unclassified one, then a device that Microsoft's compatibility pack
   --  translates through Direct3D 12 (its name says "Direct3D12"), and a
   --  software renderer last. A host can list several, and the first listed
   --  need not be one that draws well or at all.
   --
   --  @param Kind The device's VkPhysicalDeviceType: 0 other, 1 integrated,
   --    2 discrete, 3 virtual, 4 CPU.
   --  @param Name The device's name as Vulkan reports it.
   --  @return The preference, 1 (least) to 6 (most).
   function Device_Preference (Kind : Natural; Name : String) return Positive;

   --  The name of the device Initialize chose, or "" before one is chosen.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return The device's name as Vulkan reports it.
   function Device_Name (Renderer : Vulkan_Renderer) return String;

   --  Return the physical device count observed during initialization.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return Physical device count reported by Vulkan.
   function Physical_Device_Count
     (Renderer : Vulkan_Renderer)
      return Interfaces.Unsigned_32;

   --  Successful icon and image atlas transfers staged since initialization.
   --  Reusing a resident texture does not increase this count.
   --  @param Renderer Renderer to inspect.
   --  @return Number of transfers, saturating at Natural'Last.
   function Atlas_Transfer_Count (Renderer : Vulkan_Renderer) return Natural;

   --  Initialize a device and a VK_EXT_headless_surface swapchain without GLFW.
   --  Use Present_Frame and Shutdown as for a window. An unavailable extension
   --  returns Vulkan_Surface_Unsupported. Creation and presentation failures
   --  remain distinct from that result.
   --  @param Renderer Renderer to initialize or replace.
   --  @param Width Surface width in pixels.
   --  @param Height Surface height in pixels.
   --  @return Vulkan_Swapchain_Ready or a failure status.
   function Initialize_Headless
     (Renderer : in out Vulkan_Renderer; Width, Height : Positive) return Vulkan_Status;

   --  Create a Vulkan window surface for Renderer.
   --
   --  @param Renderer Renderer with a live Vulkan instance.
   --  @param Window GLFW window to attach to Vulkan.
   --  @return Surface creation status.
   function Create_Surface
     (Renderer : in out Vulkan_Renderer;
      Window   : not null access Glfw.Windows.Window)
      return Vulkan_Status;

   --  Return whether Renderer has a live window surface.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return True when Renderer owns a live Vulkan surface.
   function Surface_Ready
     (Renderer : Vulkan_Renderer)
      return Boolean;

   --  Configure the presentation extent used by the swapchain path.
   --
   --  @param Renderer Renderer with a live device and surface.
   --  @param Width Framebuffer width in pixels.
   --  @param Height Framebuffer height in pixels.
   --  @return Swapchain configuration status.
   function Configure_Swapchain
     (Renderer : in out Vulkan_Renderer;
      Width    : Natural;
      Height   : Natural)
      return Vulkan_Status;

   --  Mark the swapchain as needing recreation for a new framebuffer extent.
   --
   --  @param Renderer Renderer state to update.
   --  @param Width Requested framebuffer width in pixels.
   --  @param Height Requested framebuffer height in pixels.
   procedure Request_Swapchain_Recreate
     (Renderer : in out Vulkan_Renderer;
      Width    : Natural;
      Height   : Natural);

   --  Return whether Renderer has a configured swapchain extent.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return True when Renderer can accept present batches for its extent.
   function Swapchain_Ready
     (Renderer : Vulkan_Renderer)
      return Boolean;

   --  Return the framebuffer width currently configured for presentation.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return Configured framebuffer width in pixels.
   function Frame_Width
     (Renderer : Vulkan_Renderer)
      return Natural;

   --  Return the framebuffer height currently configured for presentation.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return Configured framebuffer height in pixels.
   function Frame_Height
     (Renderer : Vulkan_Renderer)
      return Natural;

   --  Return the pending framebuffer width requested for recreation.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return Pending framebuffer width in pixels.
   function Pending_Frame_Width
     (Renderer : Vulkan_Renderer)
      return Natural;

   --  Return the pending framebuffer height requested for recreation.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return Pending framebuffer height in pixels.
   function Pending_Frame_Height
     (Renderer : Vulkan_Renderer)
      return Natural;

   --  Return a stable diagnostic snapshot for renderer state.
   --
   --  Live presentations copy the completed swapchain image into a readback
   --  buffer and expose its hash through the framebuffer-readback fields.
   --
   --  @param Renderer Renderer state to inspect.
   --  @return Aggregated renderer diagnostics.
   function Diagnostics
     (Renderer : Vulkan_Renderer)
      return Renderer_Diagnostics;

   --  Build a Vulkan-ready quad submission batch from frame and glyph commands.
   --
   --  Rectangles and glyphs are expanded into two triangles each. Coordinates
   --  are normalized to Vulkan clip space, with the top-left frame pixel at
   --  (-1, 1) and the bottom-right pixel at (1, -1). The frame is passed as its
   --  generic draw pieces so the backend stays independent of Files.Rendering.
   --
   --  @param Rectangles Opaque rectangle commands for the frame body.
   --  @param Triangles Triangle commands for the frame body.
   --  @param Icons Icon commands rasterized into the icon atlas.
   --  @param Overlay_Rectangles Rectangle commands drawn over the frame body.
   --  @param Layout Frame layout geometry used to normalize coordinates.
   --  @param Theme Palette theme recorded on the batch for downstream color.
   --  @param Text Text render result containing glyph commands.
   --  @param Images Quads behind chrome icons and text, above body rectangles.
   --    Each source is at most 2048 pixels per side. Visible sources share
   --    a 32 MiB RGBA atlas and equally bounded staging with icons. Inspect
   --    the returned Images status before accepting an image frame.
   --  @return Submission batch containing quad vertices.
   function Build_Submission
     (Rectangles         : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Triangles          : Guikit.Draw.Triangle_Command_Vectors.Vector;
      Icons              : Guikit.Draw.Icon_Command_Vectors.Vector;
      Overlay_Rectangles : Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Layout             : Guikit.Draw.Layout_Metrics;
      Theme              : Guikit.Draw.Theme_Kind;
      Text               : Guikit.Draw.Text_Render_Result;
      Images             : Guikit.Draw.Image_Quad_Vectors.Vector := Guikit.Draw.Image_Quad_Vectors.Empty_Vector)
      return Submission_Batch;

   --  Enable or disable framebuffer readback diagnostics.
   --
   --  @param Renderer Renderer state to update.
   --  @param Enabled True to copy and hash presented frames for diagnostics;
   --    False also releases the copy of the last one.
   procedure Set_Readback_Enabled
     (Renderer : in out Vulkan_Renderer;
      Enabled  : Boolean);

   --  Whether framebuffer readback diagnostics are enabled. A caller that skips
   --  presenting an unchanged frame must still present while this is on, since
   --  the readback copy is produced by the present path.
   --
   --  @param Renderer Renderer state to query.
   --  @return True when readback is enabled.
   function Readback_Enabled (Renderer : Vulkan_Renderer) return Boolean;

   --  Return the ink fraction of a layout-derived rectangle of the last frame.
   --
   --  The renderer retains a copy of the most recent read-back framebuffer;
   --  this indexes that copy with a rectangle expressed in the same framebuffer
   --  pixel coordinates the layout functions produce, delegating to
   --  Guikit.Frame_Analysis.Region_Ink_Fraction. Returns 0.0 when no
   --  readback is available or the rectangle is empty/out of range.
   --
   --  @param Renderer Renderer holding the retained framebuffer copy.
   --  @param X Left edge of the region in framebuffer pixels.
   --  @param Y Top edge of the region in framebuffer pixels.
   --  @param W Region width in pixels.
   --  @param H Region height in pixels.
   --  @return Fraction (0.0 .. 1.0) of clamped-region pixels that are ink.
   function Readback_Region_Ink_Fraction
     (Renderer : Vulkan_Renderer;
      X        : Natural;
      Y        : Natural;
      W        : Natural;
      H        : Natural)
      return Float;

   --  Return whether a layout-derived rectangle of the last frame holds ink.
   --
   --  Thresholds Readback_Region_Ink_Fraction by Min_Fraction. Returns False
   --  when no readback is available or the rectangle is empty/out of range.
   --
   --  @param Renderer Renderer holding the retained framebuffer copy.
   --  @param X Left edge of the region in framebuffer pixels.
   --  @param Y Top edge of the region in framebuffer pixels.
   --  @param W Region width in pixels.
   --  @param H Region height in pixels.
   --  @param Min_Fraction Minimum ink fraction for the region to count as drawn.
   --  @return True when the retained region's ink fraction is at least Min_Fraction.
   function Readback_Region_Has_Ink
     (Renderer     : Vulkan_Renderer;
      X            : Natural;
      Y            : Natural;
      W            : Natural;
      H            : Natural;
      Min_Fraction : Float :=
        Guikit.Frame_Analysis.Default_Region_Ink_Fraction)
      return Boolean;

   --  Wait for the last submitted frame and take its read-back now, rather
   --  than when the next frame starts. Does nothing when no read-back is
   --  pending (Set_Readback_Enabled was off for that frame).
   --
   --  @param Renderer Renderer whose last frame to read back.
   procedure Settle_Readback (Renderer : in out Vulkan_Renderer);

   --  One pixel of the last read-back frame.
   --
   --  @param Renderer Renderer holding the retained framebuffer copy.
   --  @param X Column, from the left.
   --  @param Y Row, from the top.
   --  @return The pixel's four bytes in the order read back, the first in the
   --  highest byte; 0 when there is no read-back or the pixel is outside it.
   function Readback_Pixel (Renderer : Vulkan_Renderer; X, Y : Natural) return Interfaces.Unsigned_32;

   --  @param Renderer Renderer state to inspect.
   --  @return Samples per pixel the colour target is drawn with: 1 without
   --  multisampling.
   function Color_Samples (Renderer : Vulkan_Renderer) return Positive;

   --  Submit a prepared frame batch to the renderer presentation path.
   --
   --  On a live swapchain this records commands and presents the image. When
   --  readback diagnostics are enabled, it also queues framebuffer readback.
   --  Without a live surface it records a skipped presentation without touching
   --  native window state.
   --
   --  @param Renderer Renderer state to present through.
   --  @param Batch Prepared Vulkan submission batch.
   --  @return Presentation status.
   function Present
     (Renderer : in out Vulkan_Renderer;
      Batch    : Submission_Batch)
      return Vulkan_Status;

   --  Bring the renderer up to a presentable state for a Width x Height window,
   --  resize-aware and idempotent per frame. On first calls it initializes the
   --  instance/device, then creates the window surface, then configures the
   --  swapchain; on later calls it reconfigures the swapchain when the window
   --  size changes. Init and surface creation are attempted once each and not
   --  retried on failure. Call once per frame before building the submission.
   --
   --  @param Renderer Renderer state to bring up.
   --  @param Window GLFW window to present into.
   --  @param Width Current framebuffer width in pixels.
   --  @param Height Current framebuffer height in pixels.
   procedure Ensure_Ready
     (Renderer : in out Vulkan_Renderer;
      Window   : not null access Glfw.Windows.Window;
      Width    : Natural;
      Height   : Natural);

   --  Present a submission, recovering from an out-of-date swapchain: when
   --  Present reports the swapchain must be recreated, reconfigure it at
   --  Width x Height and present once more.
   --
   --  @param Renderer Renderer state to present through.
   --  @param Batch Prepared Vulkan submission batch.
   --  @param Width Framebuffer width for a swapchain recreate.
   --  @param Height Framebuffer height for a swapchain recreate.
   --  @return Final presentation status.
   function Present_Frame
     (Renderer : in out Vulkan_Renderer;
      Batch    : Submission_Batch;
      Width    : Natural;
      Height   : Natural)
      return Vulkan_Status;

private
   Max_Swapchain_Images : constant Positive := 8;

   type Swapchain_Image_Array is array (Positive range 1 .. Max_Swapchain_Images) of Vk.Image_T;
   type Image_View_Array is array (Positive range 1 .. Max_Swapchain_Images) of Vk.Image_View_T;
   type Framebuffer_Array is array (Positive range 1 .. Max_Swapchain_Images) of Vk.Framebuffer_T;
   type Command_Buffer_Array is array (Positive range 1 .. Max_Swapchain_Images) of Vk.Command_Buffer_T;
   type Semaphore_Handle_Array is array (Positive range 1 .. Max_Swapchain_Images) of Vk.Semaphore_T;
   --  One render-finished semaphore per swapchain image; see Present for why.

   type Retained_Frame_Access is access Guikit.Frame_Analysis.Byte_Array;
   --  Heap copy of the last read-back framebuffer, retained so layout-derived
   --  region checks can index it after the mapped Vulkan memory is unmapped.

   --  What the atlas's descriptor binding names: nothing yet (Unwritten),
   --  the texture's own live view (Current), the text atlas's live view
   --  standing in for the icon atlas while the icon atlas has none
   --  (Fallback; the icon binding only), or a view since destroyed (Stale),
   --  which the descriptor set must not be bound with. Whenever the text
   --  binding is Current the icon binding is Current or Fallback, so both
   --  bindings name a live view and the set may be bound.
   type Atlas_Binding_State is (Binding_Unwritten, Binding_Current, Binding_Fallback, Binding_Stale);

   --  A texture the shaders sample -- the text atlas or the icon atlas --
   --  and the host-visible staging buffer its pixels are copied through.
   type Atlas_Texture is record
      Image            : Vk.Image_T := System.Null_Address;
      Memory           : Vk.Device_Memory_T := System.Null_Address;
      View             : Vk.Image_View_T := System.Null_Address;
      Sampler          : Vk.Sampler_T := System.Null_Address;
      Staging_Buffer   : Vk.Buffer_T := System.Null_Address;
      Staging_Memory   : Vk.Device_Memory_T := System.Null_Address;
      --  The texture's size and format, while Texture_Live.
      Width            : Natural := 0;
      Height           : Natural := 0;
      Format           : Atlas_Texture_Format := Atlas_Texture_None;
      --  The staging buffer's size in bytes, while Staging_Live.
      Staging_Capacity : Natural := 0;
      Texture_Live     : Boolean := False;
      Staging_Live     : Boolean := False;
      --  The image has been moved out of its undefined layout once.
      Initialized      : Boolean := False;
      --  Pixels wait in the staging buffer for the next command buffer to
      --  copy them into the image.
      Upload_Pending   : Boolean := False;
      --  What the atlas's descriptor binding names.
      Binding          : Atlas_Binding_State := Binding_Unwritten;
   end record;

   --  The two textures the shaders sample: the glyph atlas (descriptor
   --  binding 0, one coverage byte per pixel) and the icon atlas (binding 1).
   type Atlas_Kind is (Text_Atlas, Icon_Atlas);

   type Atlas_Texture_Array is array (Atlas_Kind) of Atlas_Texture;

   type Vulkan_Renderer is record
      Instance              : Vk.Instance_T := System.Null_Address;
      Physical_Device       : Vk.Physical_Device_T := System.Null_Address;
      --  Whether the device reports what the process uses of its memory
      --  (VK_EXT_memory_budget), checked before each allocation. Never on a
      --  CPU device, whose memory is the process's own.
      Memory_Budget         : Boolean := False;
      Device                : Vk.Device_T := System.Null_Address;
      Graphics_Queue        : Vk.Queue_T := System.Null_Address;
      Surface               : Vk.Surface_KHR_T := System.Null_Address;
      Swapchain             : Vk.Swapchain_KHR_T := System.Null_Address;
      Render_Pass           : Vk.Render_Pass_T := System.Null_Address;
      Color_MSAA_Image      : Vk.Image_T := System.Null_Address;
      Color_MSAA_Memory     : Vk.Device_Memory_T := System.Null_Address;
      Color_MSAA_View       : Vk.Image_View_T := System.Null_Address;
      Color_MSAA_Live       : Boolean := False;
      Color_Sample_Count    : Vk.Sample_Count_Flag_Bits_T := Vk.SAMPLE_COUNT_1_BIT;
      Descriptor_Set_Layout : Vk.Descriptor_Set_Layout_T := System.Null_Address;
      Descriptor_Pool       : Vk.Descriptor_Pool_T := System.Null_Address;
      Descriptor_Set        : Vk.Descriptor_Set_T := System.Null_Address;
      Pipeline_Layout       : Vk.Pipeline_Layout_T := System.Null_Address;
      Graphics_Pipeline     : Vk.Pipeline_T := System.Null_Address;
      Command_Pool          : Vk.Command_Pool_T := System.Null_Address;
      Vertex_Buffer         : Vk.Buffer_T := System.Null_Address;
      Vertex_Memory         : Vk.Device_Memory_T := System.Null_Address;
      --  What the vertex memory holds since it was last written, so a frame
      --  that draws the same vertices in the same theme skips the copy.
      Uploaded_Vertices       : Vertex_Vectors.Vector;
      Uploaded_Theme          : Guikit.Draw.Theme_Kind := Guikit.Draw.Theme_Dark;
      --  Guikit.Draw.Palette_Version when the vertices were last uploaded.
      Uploaded_Palette        : Natural := Natural'Last;
      --  The icon vertices in the memory are collapsed (Upload_Vertices).
      Uploaded_Icons_Hidden   : Boolean := False;
      Uploaded_Vertices_Valid : Boolean := False;
      --  The last frame's icon atlas upload failed, so its icons were not
      --  drawn (Renderer_Diagnostics.Icon_Atlas_Upload_Failed).
      Atlas_Transfers : Natural := 0;
      Icon_Atlas_Failed       : Boolean := False;
      --  The text atlas version and icon atlas signature this renderer's
      --  textures hold, cleared when a present fails.
      Uploaded_Atlas_Version  : Natural := 0;
      Uploaded_Icon_Signature : Ada.Strings.Unbounded.Unbounded_String;
      --  The glyph atlas and the icon atlas.
      Atlases               : Atlas_Texture_Array;
      Readback_Buffer      : Vk.Buffer_T := System.Null_Address;
      Readback_Memory      : Vk.Device_Memory_T := System.Null_Address;
      Image_Available       : Vk.Semaphore_T := System.Null_Address;
      Render_Finished       : Semaphore_Handle_Array := [others => System.Null_Address];
      In_Flight             : Vk.Fence_T := System.Null_Address;
      Swapchain_Images      : Swapchain_Image_Array := [others => System.Null_Address];
      Image_Views           : Image_View_Array := [others => System.Null_Address];
      Framebuffers          : Framebuffer_Array := [others => System.Null_Address];
      Command_Buffers       : Command_Buffer_Array := [others => System.Null_Address];
      Instance_Live         : Boolean := False;
      Device_Live           : Boolean := False;
      Surface_Live          : Boolean := False;
      Swapchain_Live        : Boolean := False;
      Render_Targets_Live   : Boolean := False;
      Descriptor_Live       : Boolean := False;
      Texture_Binding_Count : Natural := 0;
      Pipeline_Live         : Boolean := False;
      Vertex_Buffer_Live    : Boolean := False;
      Commands_Live         : Boolean := False;
      Sync_Live             : Boolean := False;
      Swapchain_Configured  : Boolean := False;
      Swapchain_Pending     : Boolean := False;
      Init_Attempted        : Boolean := False;
      Surface_Attempted     : Boolean := False;
      Frame_Width_Value     : Natural := 0;
      Frame_Height_Value    : Natural := 0;
      Queue_Family_Index    : Interfaces.Unsigned_32 := 0;
      Swapchain_Image_Count : Interfaces.Unsigned_32 := 0;
      Render_Target_Count   : Interfaces.Unsigned_32 := 0;
      Command_Buffer_Count  : Interfaces.Unsigned_32 := 0;
      Current_Image_Index   : Interfaces.Unsigned_32 := 0;
      Vertex_Buffer_Capacity : Natural := 0;
      Readback_Capacity    : Natural := 0;
      Readback_Bytes       : Natural := 0;
      Readback_Enabled     : Boolean := False;
      Readback_Pending     : Boolean := False;
      Readback_Ready       : Boolean := False;
      Last_Readback_Hash   : Interfaces.Unsigned_32 := 0;
      Submitted_Frames     : Natural := 0;
      Readback_Pending_Frame : Natural := 0;
      Last_Readback_Frame  : Natural := 0;
      Last_Frame_Metrics   : Guikit.Frame_Analysis.Frame_Metrics;
      Last_Frame_Passed    : Boolean := False;
      Readback_Copy        : Retained_Frame_Access := null;
      Readback_Copy_Length : Natural := 0;
      Readback_Copy_Width  : Natural := 0;
      Readback_Copy_Height : Natural := 0;
      Pending_Width_Value   : Natural := 0;
      Pending_Height_Value  : Natural := 0;
      Presented_Frames      : Natural := 0;
      Skipped_Frames        : Natural := 0;
      Failed_Frames         : Natural := 0;
      Last_Vertex_Count     : Natural := 0;
      Last_Texture_Count    : Natural := 0;
      Last_Used_Mixed_Textures : Boolean := False;
      Last_Status           : Vulkan_Status := Vulkan_Not_Initialized;
      Last_Vk_Result        : Interfaces.Integer_32 := 0;
      Last_Physical_Devices : Interfaces.Unsigned_32 := 0;
      Chosen_Device_Name    : Ada.Strings.Unbounded.Unbounded_String;
   end record;

end Guikit.Vulkan;
