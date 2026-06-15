using UnityEngine;

public class BezierPatchManager : MonoBehaviour
{
    [Header("Sphere Instancing Configuration")]
    public Mesh sphereMesh;          
    public Material sphereMaterial;  
    [Range(0.05f, 0.5f)]
    public float sphereScale = 0.15f; 

    [Header("Control Net Line Configuration")]
    public Material lineMaterial; // Assign your Custom/Line-INSTANCE-CUBE shader material here

    [Header("Grid Layout")]
    public int gridWidth = 10;
    public int gridLength = 10;
    public float spacing = 4.5f; 

    private Mesh combinedSphereGridMesh; 
    private Mesh combinedLineGridMesh; // Combined 3D bounding box topology
    private Matrix4x4[] instancedMatrices;
    private RenderParams sphereRenderParams; 
    private RenderParams lineRenderParams; // Render parameters for line boxes

    void Start()
    {
        BuildInstanceMatrices();
        BuildCombinedSphereMesh();
        BuildCombinedLineMesh(); // Build the 3D bounding boxes for the parallel network
        
        float totalWidth = gridWidth * spacing;
        float totalLength = gridLength * spacing;
        Bounds cullingBounds = new Bounds(
            transform.position + new Vector3(totalWidth * 0.5f, 0, totalLength * 0.5f), 
            new Vector3(totalWidth + 50f, 100f, totalLength + 50f)
        );

        sphereRenderParams = new RenderParams(sphereMaterial)
        {
            receiveShadows = true,
            shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.On,
            worldBounds = cullingBounds
        };

        // Initialize Line render configuration
        lineRenderParams = new RenderParams(lineMaterial)
        {
            receiveShadows = false,
            shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off,
            worldBounds = cullingBounds
        };
    }

    void Update()
    {
        if (instancedMatrices == null || instancedMatrices.Length == 0) 
            return;

        // 1. Render Rigid/Deforming Control Spheres
        if (combinedSphereGridMesh != null && sphereMaterial != null)
        {
            Graphics.RenderMeshInstanced(sphereRenderParams, combinedSphereGridMesh, 0, instancedMatrices);
        }

        // 2. Render Connecting Parallel Control Volumes (Cubes/Boxes)
        if (combinedLineGridMesh != null && lineMaterial != null)
        {
            Graphics.RenderMeshInstanced(lineRenderParams, combinedLineGridMesh, 0, instancedMatrices);
        }
    }
    
    void BuildCombinedLineMesh()
    {
        // 24 total segments stacked strictly one-by-one vertically.
        int totalSegments = 24;
        
        // A full 3D cube has 24 vertices (4 vertices per face * 6 faces)
        // and 36 indices (6 indices per face * 6 faces)
        Vector3[] vertices = new Vector3[totalSegments * 24];
        Vector3[] directions = new Vector3[totalSegments * 24]; // Direction vector of the segment line
        Vector2[] sideOffsets = new Vector2[totalSegments * 24]; // Pack Width sign (X) and Height sign (Y) for thickness expansion
        Vector2[] lengthOffsets = new Vector2[totalSegments * 24]; // Pack Length sign (X) to extend start/end bounds
        int[] indices = new int[totalSegments * 36];

        int vertIdx = 0;
        int triIdx = 0;

        // Normals representing the 6 directional faces of a unit box
        Vector3[] faceNormals = {
            new Vector3(0, 0, 1),  new Vector3(0, 0, -1), // Front, Back
            new Vector3(1, 0, 0),  new Vector3(-1, 0, 0), // Right, Left
            new Vector3(0, 1, 0),  new Vector3(0, -1, 0)  // Top, Bottom
        };

        // Half-length constraint of the lines (spans from -2.25 to 2.25 horizontally)
        float halfLength = 2.25f;

        // Helper action to construct a full 3D bounding box around the segment center line
        System.Action<float> MeshBoxSegment = (yPos) => 
        {
            Vector3 center = new Vector3(0f, yPos, 0f);
            Vector3 dir = Vector3.right; // The baseline path runs horizontally along the X-axis

            // Loop explicitly through 6 faces to construct solid cube geometry
            for (int face = 0; face < 6; face++)
            {
                // Coordinates mapping out local [Length (X), Height (Y), Width (Z)] sign orientations per vertex corner
                Vector3[] corners = new Vector3[4];
                
                if (face == 0) { // Front Face
                    corners[0] = new Vector3(-1, -1,  1); corners[1] = new Vector3( 1, -1,  1);
                    corners[2] = new Vector3(  1,  1,  1); corners[3] = new Vector3(-1,  1,  1);
                } else if (face == 1) { // Back Face
                    corners[0] = new Vector3( 1, -1, -1); corners[1] = new Vector3(-1, -1, -1);
                    corners[2] = new Vector3(-1,  1, -1); corners[3] = new Vector3( 1,  1, -1);
                } else if (face == 2) { // Right Face
                    corners[0] = new Vector3( 1, -1,  1); corners[1] = new Vector3( 1, -1, -1);
                    corners[2] = new Vector3( 1,  1, -1); corners[3] = new Vector3( 1,  1,  1);
                } else if (face == 3) { // Left Face
                    corners[0] = new Vector3(-1, -1, -1); corners[1] = new Vector3(-1, -1,  1);
                    corners[2] = new Vector3(-1,  1,  1); corners[3] = new Vector3(-1,  1, -1);
                } else if (face == 4) { // Top Face
                    corners[0] = new Vector3(-1,  1,  1); corners[1] = new Vector3( 1,  1,  1);
                    corners[2] = new Vector3( 1,  1, -1); corners[3] = new Vector3(-1,  1, -1);
                } else { // Bottom Face
                    corners[0] = new Vector3(-1, -1, -1); corners[1] = new Vector3( 1, -1, -1);
                    corners[2] = new Vector3( 1, -1,  1); corners[3] = new Vector3(-1, -1,  1);
                }

                for (int v = 0; v < 4; v++)
                {
                    int cV = vertIdx + v;
                    Vector3 cSign = corners[v]; 

                    // Anchor the vertex baseline at the line horizontal span boundaries
                    vertices[cV] = center + new Vector3(cSign.x * halfLength, 0f, 0f);
                    
                    // Pass the line's forward vector direction down to the custom vertex normal stream
                    directions[cV] = dir; 
                    
                    // Stash expansion attribute multiplier mappings safely inside the texture coordinates
                    sideOffsets[cV] = new Vector2(cSign.z, cSign.y);   // uv:  X = Width sign,  Y = Height sign
                    lengthOffsets[cV] = new Vector2(cSign.x, 0f);      // uv2: X = Length sign
                }

                // Clockwise order layout to assemble two triangles forming a solid face
                indices[triIdx + 0] = vertIdx + 0;
                indices[triIdx + 1] = vertIdx + 2;
                indices[triIdx + 2] = vertIdx + 1;

                indices[triIdx + 3] = vertIdx + 0;
                indices[triIdx + 4] = vertIdx + 3;
                indices[triIdx + 5] = vertIdx + 2;

                vertIdx += 4;
                triIdx += 6;
            }
        };

        // Loop through all 24 lines individually to separate them uniformly along Y
        for (int i = 0; i < totalSegments; i++)
        {
            // Centers the stack cleanly around Y = 0.
            float yPos = ((float)i - 11.5f) * 0.25f;
            MeshBoxSegment(yPos);
        }

        combinedLineGridMesh = new Mesh();
        combinedLineGridMesh.name = "Control_Net_Parallel_Boxes_Mesh";
        combinedLineGridMesh.vertices = vertices;
        combinedLineGridMesh.normals = directions;  // Structural segment line direction vector channel 
        combinedLineGridMesh.uv = sideOffsets;      // Width and Height directional signs passed inside UV1 
        combinedLineGridMesh.uv2 = lengthOffsets;   // Length boundary extension sign passed inside UV2

        // Use standard Triangle mesh topology for closed 3D block projection
        combinedLineGridMesh.SetIndices(indices, MeshTopology.Triangles, 0);
        combinedLineGridMesh.RecalculateBounds();
    }

    void BuildCombinedSphereMesh()
    {
        if (sphereMesh == null) return;

        Vector3[] sourceVertices = sphereMesh.vertices;
        int[] sourceTriangles = sphereMesh.triangles;

        int totalVerts = sourceVertices.Length * 16;
        int totalTris = sourceTriangles.Length * 16;

        Vector3[] combinedVertices = new Vector3[totalVerts];
        Vector2[] combinedUV2s = new Vector2[totalVerts]; 
        int[] combinedTriangles = new int[totalTris];

        int vertOffset = 0;
        int triOffset = 0;

        for (int i = 0; i < 16; i++)
        {
            int cx = i % 4;
            int cz = i / 4;
            
            float xCenter = (float)cx * 1.5f - 2.25f;
            float zCenter = (float)cz * 1.5f - 2.25f;
            Vector3 sphereCenter = new Vector3(xCenter, 0, zCenter);

            for (int v = 0; v < sourceVertices.Length; v++)
            {
                int currentVertIndex = vertOffset + v;
                combinedVertices[currentVertIndex] = sphereCenter + (sourceVertices[v] * sphereScale);
                combinedUV2s[currentVertIndex] = new Vector2(xCenter, zCenter);
            }

            for (int t = 0; t < sourceTriangles.Length; t++)
            {
                combinedTriangles[triOffset + t] = vertOffset + sourceTriangles[t];
            }

            vertOffset += sourceVertices.Length;
            triOffset += sourceTriangles.Length;
        }

        combinedSphereGridMesh = new Mesh();
        combinedSphereGridMesh.name = "Rigid_Control_Points_Grid";
        combinedSphereGridMesh.vertices = combinedVertices;
        combinedSphereGridMesh.uv2 = combinedUV2s; 
        combinedSphereGridMesh.triangles = combinedTriangles;
        
        combinedSphereGridMesh.RecalculateNormals();
        combinedSphereGridMesh.RecalculateBounds();
    }

    void BuildInstanceMatrices()
    {
        int count = gridWidth * gridLength;
        if (count > 1023) count = 1023; 

        instancedMatrices = new Matrix4x4[count];

        int index = 0;
        for (int z = 0; z < gridLength; z++)
        {
            for (int x = 0; x < gridWidth; x++)
            {
                if (index >= count) break;
                Vector3 position = new Vector3(x * spacing, 0, z * spacing) + transform.position;
                instancedMatrices[index] = Matrix4x4.TRS(position, Quaternion.identity, Vector3.one);
                index++;
            }
        }
    }
}