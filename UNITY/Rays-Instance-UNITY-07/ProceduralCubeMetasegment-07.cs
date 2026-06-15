using UnityEngine;

public class ProceduralCubeMetasegment_07 : MonoBehaviour
{
    [Header("Sphere Instancing Configuration")]
    public Mesh sphereMesh;          
    public Material sphereMaterial;  
    [Range(0.05f, 0.5f)]
    public float sphereScale = 0.15f; 

    [Header("Control Net Line Configuration")]
    public Material lineMaterial; // Assign your Custom/ProceduralCubeMetasegment4 shader material here

    [Header("Grid Layout")]
    public int gridWidth = 10;
    public int gridLength = 10;
    public float spacing = 4.5f; 

    [Header("Visual Configurations")]
    public Color metaballColor = new Color(1.0f, 0.6f, 0.0f, 1.0f); // Neon Amber
    [Range(0.01f, 0.4f)] public float baseLineRadius = 0.12f; //
    public Color wireframeColor = new Color(1.0f, 1.0f, 1.0f, 1.0f); // Solid White
    [Range(0.001f, 0.1f)] public float wireframeThickness = 0.02f; //

    private Mesh combinedSphereGridMesh; 
    private Mesh combinedLineGridMesh; // Combined 3D bounding box topology
    private Matrix4x4[] instancedMatrices; //
    private RenderParams sphereRenderParams; //
    private RenderParams lineRenderParams; // Render parameters for line boxes
    
    // Explicit property block to force instance parameters onto the GPU buffer stream uniformly
    private MaterialPropertyBlock propertyBlock; 

    void Start()
    {
        BuildInstanceMatrices(); //
        BuildCombinedSphereMesh(); //
        BuildCombinedLineMesh(); // Build the 3D bounding boxes for the parallel network
        
        // Initialize the GPU property block container
        propertyBlock = new MaterialPropertyBlock();

        float totalWidth = gridWidth * spacing; //
        float totalLength = gridLength * spacing; //
        Bounds cullingBounds = new Bounds(
            transform.position + new Vector3(totalWidth * 0.5f, 0, totalLength * 0.5f), 
            new Vector3(totalWidth + 50f, 100f, totalLength + 50f)
        ); //

        sphereRenderParams = new RenderParams(sphereMaterial)
        {
            receiveShadows = true, //
            shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.On, //
            worldBounds = cullingBounds //
        };

        // Initialize Line render configuration
        lineRenderParams = new RenderParams(lineMaterial)
        {
            receiveShadows = false, //
            shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off, //
            worldBounds = cullingBounds //
        };
    }

    void Update()
    {
        if (instancedMatrices == null || instancedMatrices.Length == 0) //
            return; //

        // 1. Pack properties into the block container to resolve Direct3D 11 initialization hiccups on Index 0
        propertyBlock.SetColor("_Color", metaballColor);
        propertyBlock.SetFloat("_LineRadius", baseLineRadius);
        propertyBlock.SetColor("_WireColor", wireframeColor);
        propertyBlock.SetFloat("_WireThickness", wireframeThickness);

        // 2. Link properties to the active rendering loop parameters
        sphereRenderParams.matProps = propertyBlock;
        lineRenderParams.matProps = propertyBlock;

        // 3. Render Rigid/Deforming Control Spheres
        if (combinedSphereGridMesh != null && sphereMaterial != null) //
        {
            Graphics.RenderMeshInstanced(sphereRenderParams, combinedSphereGridMesh, 0, instancedMatrices); //
        }

        // 4. Render Connecting Parallel Control Volumes (Cubes/Boxes)
        if (combinedLineGridMesh != null && lineMaterial != null) //
        {
            Graphics.RenderMeshInstanced(lineRenderParams, combinedLineGridMesh, 0, instancedMatrices); //
        }
    }
    
    void BuildCombinedLineMesh()
    {
        int totalSegments = 24; //
        
        Vector3[] vertices = new Vector3[totalSegments * 24]; //
        Vector3[] directions = new Vector3[totalSegments * 24]; //
        Vector2[] sideOffsets = new Vector2[totalSegments * 24]; //
        Vector2[] lengthOffsets = new Vector2[totalSegments * 24]; //
        int[] indices = new int[totalSegments * 36]; //

        int vertIdx = 0; //
        int triIdx = 0; //
        float halfLength = 2.25f; //

        System.Action<float> MeshBoxSegment = (yPos) => 
        {
            Vector3 center = new Vector3(0f, yPos, 0f); //
            Vector3 dir = Vector3.right; //

            for (int face = 0; face < 6; face++)
            {
                Vector3[] corners = new Vector3[4]; //
                
                if (face == 0) { // Front Face
                    corners[0] = new Vector3(-1, -1,  1); corners[1] = new Vector3( 1, -1,  1); //
                    corners[2] = new Vector3(  1,  1,  1); corners[3] = new Vector3(-1,  1,  1); //
                } else if (face == 1) { // Back Face
                    corners[0] = new Vector3( 1, -1, -1); corners[1] = new Vector3(-1, -1, -1); //
                    corners[2] = new Vector3(-1,  1, -1); corners[3] = new Vector3( 1,  1, -1); //
                } else if (face == 2) { // Right Face
                    corners[0] = new Vector3( 1, -1,  1); corners[1] = new Vector3( 1, -1, -1); //
                    corners[2] = new Vector3( 1,  1, -1); corners[3] = new Vector3( 1,  1,  1); //
                } else if (face == 3) { // Left Face
                    corners[0] = new Vector3(-1, -1, -1); corners[1] = new Vector3(-1, -1,  1); //
                    corners[2] = new Vector3(-1,  1,  1); corners[3] = new Vector3(-1,  1, -1); //
                } else if (face == 4) { // Top Face
                    corners[0] = new Vector3(-1,  1,  1); corners[1] = new Vector3( 1,  1,  1); //
                    corners[2] = new Vector3( 1,  1, -1); corners[3] = new Vector3(-1,  1, -1); //
                } else { // Bottom Face
                    corners[0] = new Vector3(-1, -1, -1); corners[1] = new Vector3( 1, -1, -1); //
                    corners[2] = new Vector3( 1, -1,  1); corners[3] = new Vector3(-1, -1,  1); //
                }

                for (int v = 0; v < 4; v++)
                {
                    int cV = vertIdx + v; //
                    Vector3 cSign = corners[v];  //

                    vertices[cV] = center + new Vector3(cSign.x * halfLength, 0f, 0f); //
                    directions[cV] = dir;  //
                    sideOffsets[cV] = new Vector2(cSign.z, cSign.y);   //
                    lengthOffsets[cV] = new Vector2(cSign.x, 0f);      //
                }

                indices[triIdx + 0] = vertIdx + 0; //
                indices[triIdx + 1] = vertIdx + 2; //
                indices[triIdx + 2] = vertIdx + 1; //

                indices[triIdx + 3] = vertIdx + 0; //
                indices[triIdx + 4] = vertIdx + 3; //
                indices[triIdx + 5] = vertIdx + 2; //

                vertIdx += 4; //
                triIdx += 6; //
            }
        };

        for (int i = 0; i < totalSegments; i++) //
        {
            float yPos = ((float)i - 11.5f) * 0.25f; //
            MeshBoxSegment(yPos); //
        }

        combinedLineGridMesh = new Mesh(); //
        combinedLineGridMesh.name = "Control_Net_Parallel_Boxes_Mesh"; //
        combinedLineGridMesh.vertices = vertices; //
        combinedLineGridMesh.normals = directions;  //
        combinedLineGridMesh.uv = sideOffsets;      //
        combinedLineGridMesh.uv2 = lengthOffsets;   //

        combinedLineGridMesh.SetIndices(indices, MeshTopology.Triangles, 0); //
        combinedLineGridMesh.RecalculateBounds(); //
    }

    void BuildCombinedSphereMesh()
    {
        if (sphereMesh == null) return; //

        Vector3[] sourceVertices = sphereMesh.vertices; //
        int[] sourceTriangles = sphereMesh.triangles; //

        int totalVerts = sourceVertices.Length * 16; //
        int totalTris = sourceTriangles.Length * 16; //

        Vector3[] combinedVertices = new Vector3[totalVerts]; //
        Vector2[] combinedUV2s = new Vector2[totalVerts];  //
        int[] combinedTriangles = new int[totalTris]; //

        int vertOffset = 0; //
        int triOffset = 0; //

        for (int i = 0; i < 16; i++) //
        {
            int cx = i % 4; //
            int cz = i / 4; //
            
            float xCenter = (float)cx * 1.5f - 2.25f; //
            float zCenter = (float)cz * 1.5f - 2.25f; //
            Vector3 sphereCenter = new Vector3(xCenter, 0, zCenter); //

            for (int v = 0; v < sourceVertices.Length; v++) //
            {
                int currentVertIndex = vertOffset + v; //
                combinedVertices[currentVertIndex] = sphereCenter + (sourceVertices[v] * sphereScale); //
                combinedUV2s[currentVertIndex] = new Vector2(xCenter, zCenter); //
            }

            for (int t = 0; t < sourceTriangles.Length; t++) //
            {
                combinedTriangles[triOffset + t] = vertOffset + sourceTriangles[t]; //
            }

            vertOffset += sourceVertices.Length; //
            triOffset += sourceTriangles.Length; //
        }

        combinedSphereGridMesh = new Mesh(); //
        combinedSphereGridMesh.name = "Rigid_Control_Points_Grid"; //
        combinedSphereGridMesh.vertices = combinedVertices; //
        combinedSphereGridMesh.uv2 = combinedUV2s;  //
        combinedSphereGridMesh.triangles = combinedTriangles; //
        
        combinedSphereGridMesh.RecalculateNormals(); //
        combinedSphereGridMesh.RecalculateBounds(); //
    }

    void BuildInstanceMatrices()
    {
        int count = gridWidth * gridLength; //
        if (count > 1023) count = 1023;  //

        instancedMatrices = new Matrix4x4[count]; //

        int index = 0; //
        for (int z = 0; z < gridLength; z++) //
        {
            for (int x = 0; x < gridWidth; x++) //
            {
                if (index >= count) break; //
                Vector3 position = new Vector3(x * spacing, 0, z * spacing) + transform.position; //
                instancedMatrices[index] = Matrix4x4.TRS(position, Quaternion.identity, Vector3.one); //
                index++; //
            }
        }
    }
}