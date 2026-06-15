using UnityEngine;

[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public class ProceduralCubeMetasegment_08 : MonoBehaviour
{
    [Header("Shader & Material")]
    public Shader metaballShader;
    public Material metaballMaterial;

    [Header("Visual Configurations")]
    [ColorUsage(true, true)] public Color metaballColor = new Color(1.0f, 0.6f, 0.0f, 1.0f); // Neon Amber
    [Range(0.01f, 0.4f)] public float baseLineRadius = 0.12f;

    [Header("Wireframe Settings")]
    [ColorUsage(true, true)] public Color wireframeColor = new Color(1.0f, 1.0f, 1.0f, 0.3f); // Translucent White
    [Range(0.001f, 0.02f)] public float wireframeThickness = 0.005f;

    private Mesh singleCubeMesh;
    private MeshFilter meshFilter;
    private MeshRenderer meshRenderer;
    private MaterialPropertyBlock propertyBlock;

    void Start()
    {
        meshFilter = GetComponent<MeshFilter>();
        meshRenderer = GetComponent<MeshRenderer>();

        // Material Initialization Fallbacks
        if (metaballMaterial == null && metaballShader != null)
        {
            metaballMaterial = new Material(metaballShader);
        }
        else if (metaballMaterial == null)
        {
            metaballShader = Shader.Find("Custom/ProceduralCubeMetasegment5");
            if (metaballShader != null)
                metaballMaterial = new Material(metaballShader);
            else
                Debug.LogError("Shader missing! Please assign Custom/ProceduralCubeMetasegment5");
        }

        // Assign material to renderer
        meshRenderer.material = metaballMaterial;

        BuildSingleCubeMesh();
        propertyBlock = new MaterialPropertyBlock();
    }

    void Update()
    {
        if (metaballMaterial == null) return;

        // Update properties safely via PropertyBlock to prevent material leaking
        propertyBlock.SetColor("_Color", metaballColor);
        propertyBlock.SetFloat("_LineRadius", baseLineRadius);
        propertyBlock.SetColor("_WireColor", wireframeColor);
        propertyBlock.SetFloat("_WireThickness", wireframeThickness);

        meshRenderer.SetPropertyBlock(propertyBlock);
    }

    void BuildSingleCubeMesh()
    {
        // 0.5f half-extents creates a strict 1x1x1 bounding box centered at (0,0,0) local space
        float size = 0.5f;
        
        Vector3[] vertices = new Vector3[24];
        int[] indices = new int[36];

        // Front Face
        vertices[0] = new Vector3(-size, -size,  size); vertices[1] = new Vector3( size, -size,  size);
        vertices[2] = new Vector3( size,  size,  size); vertices[3] = new Vector3(-size,  size,  size);

        // Back Face
        vertices[4] = new Vector3( size, -size, -size); vertices[5] = new Vector3(-size, -size, -size);
        vertices[6] = new Vector3(-size,  size, -size); vertices[7] = new Vector3( size,  size, -size);

        // Left Face
        vertices[8] = new Vector3(-size, -size, -size); vertices[9] = new Vector3(-size, -size,  size);
        vertices[10] = new Vector3(-size,  size,  size); vertices[11] = new Vector3(-size,  size, -size);

        // Right Face
        vertices[12] = new Vector3( size, -size,  size); vertices[13] = new Vector3( size, -size, -size);
        vertices[14] = new Vector3( size,  size, -size); vertices[15] = new Vector3( size,  size,  size);

        // Top Face
        vertices[16] = new Vector3(-size,  size,  size); vertices[17] = new Vector3( size,  size,  size);
        vertices[18] = new Vector3( size,  size, -size); vertices[19] = new Vector3(-size,  size, -size);

        // Bottom Face
        vertices[20] = new Vector3(-size, -size, -size); vertices[21] = new Vector3( size, -size, -size);
        vertices[22] = new Vector3( size, -size,  size); vertices[23] = new Vector3(-size, -size,  size);

        int triIdx = 0;
        for (int i = 0; i < 24; i += 4)
        {
            indices[triIdx + 0] = i + 0;
            indices[triIdx + 1] = i + 2;
            indices[triIdx + 2] = i + 1;

            indices[triIdx + 3] = i + 0;
            indices[triIdx + 4] = i + 3;
            indices[triIdx + 5] = i + 2;

            triIdx += 6;
        }

        singleCubeMesh = new Mesh();
        singleCubeMesh.name = "Procedural_Bounding_Cube";
        singleCubeMesh.vertices = vertices;
        singleCubeMesh.triangles = indices;
        singleCubeMesh.RecalculateBounds();

        meshFilter.mesh = singleCubeMesh;
    }
}